/**
 * cl_mrac: external cascade controller for PX4 SITL (SIH).
 *
 * Runs ctrl_step (C++ port, cl_mrac_core.hpp) on every gyro sample, using the
 * EKF2 estimates (vehicle_local_position, vehicle_attitude) and the filtered
 * gyro (vehicle_angular_velocity), and publishes actuator_motors directly.
 * control_allocator must be stopped before arming.  Frames: PX4 NED/FRD are
 * converted to the z-up world / z-up body convention with
 * S = diag(1,-1,-1) (rotation by pi about x).
 *
 * usage: cl_mrac start -c <0:LQR|1:CL-Both> -s <2:S2 path|3:hover> -T <s> -f <log.csv> [-g]
 *   -g  use SIH ground-truth states instead of the estimator (diagnostic)
 */
#include <px4_platform_common/module.h>
#include <px4_platform_common/getopt.h>
#include <px4_platform_common/px4_work_queue/WorkItem.hpp>
#include <px4_platform_common/log.h>
#include <drivers/drv_hrt.h>
#include <uORB/Publication.hpp>
#include <uORB/Subscription.hpp>
#include <uORB/SubscriptionCallback.hpp>
#include <uORB/topics/actuator_motors.h>
#include <uORB/topics/vehicle_angular_velocity.h>
#include <uORB/topics/vehicle_attitude.h>
#include <uORB/topics/vehicle_local_position.h>
#include <chrono>
#include <cstdio>
#include <cstring>
#include <cmath>
#include "cl_mrac_core.hpp"
#include "traj.hpp"

using namespace time_literals;

static double s_gain_o = 1280.0;   // E5: CL-Both outer gain (inner = 10x), set by -G
static double s_tau_e = 0.0;       // estimate filter for the adaptive part (s), set by -E <ms>

class ClMrac : public ModuleBase<ClMrac>, public px4::WorkItem
{
public:
	ClMrac(int ctrl, int scen, double T, const char *file, bool gt) :
		WorkItem(MODULE_NAME, px4::wq_configurations::rate_ctrl),
		_ctrl(ctrl), _scen(scen), _T(T), _gt(gt),
		_gyro_sub(this, gt ? ORB_ID(vehicle_angular_velocity_groundtruth) : ORB_ID(vehicle_angular_velocity))
	{
		strncpy(_file, file, sizeof(_file) - 1);
	}
	~ClMrac() override { close_log(); }

	static int task_spawn(int argc, char *argv[]);
	static int custom_command(int argc, char *argv[]) { return print_usage("unknown command"); }
	static int print_usage(const char *reason = nullptr);
	int print_status() override;
	bool init();

private:
	void Run() override;
	void close_log();

	int _ctrl, _scen; double _T; bool _gt; char _file[256] {};
	uORB::SubscriptionCallbackWorkItem _gyro_sub;
	uORB::Subscription _lpos_sub{ORB_ID(vehicle_local_position)};
	uORB::Subscription _att_sub{ORB_ID(vehicle_attitude)};
	uORB::Subscription _lpos_gt_sub{ORB_ID(vehicle_local_position_groundtruth)};
	uORB::Subscription _att_gt_sub{ORB_ID(vehicle_attitude_groundtruth)};
	uORB::Subscription _gyro_gt_sub{ORB_ID(vehicle_angular_velocity_groundtruth)};
	uORB::Publication<actuator_motors_s> _motors_pub{ORB_ID(actuator_motors)};

	vehicle_local_position_s _lpos{}, _lpos_gt{};
	vehicle_attitude_s _att{}, _att_gt{};
	vehicle_angular_velocity_s _gyro_gt{};

	clmrac::Params _P{}; clmrac::Config _C{}; clmrac::State _X{};
	hrt_abstime _t0{0}, _tlast{0};
	double _p_off[3] {}, _pgt_off[3] {};
	double _Wprev[4] {}; bool _have_prev{false};
	double _tv{0}, _dw2{0}, _dw2_5{0}; long _ninc{0}, _nstep{0}, _ninc5{0};
	double _cpu_sum{0}, _cpu_max{0}; double _cpu_hist[2000] {}; // 0.05 us bins up to 100 us
	double _se5{0}; long _n5{0};
	int _logdiv{0};
	FILE *_fp{nullptr};
	bool _done{false};
};

static void ned2zup(const float a[3], double b[3]) { b[0] = a[0]; b[1] = -a[1]; b[2] = -a[2]; }

bool ClMrac::init()
{
	// ---- nominal model (design_specs.m), X layout of the SIH airframe
	const double k = 2.98e-6, b = 1.14e-7, l = 0.225, L = l / std::sqrt(2.0);
	_P.m0 = 0.468; _P.g = 9.81; _P.J0[0] = _P.J0[1] = 4.856e-3; _P.J0[2] = 8.801e-3;
	_P.Ko[0] = 4; _P.Ko[1] = 2.8301943396169817; _P.Ki[0] = 99.999999999999957; _P.Ki[1] = 14.142489172702259;
	_P.Po12 = 0.12499999999999997; _P.Po22 = 0.22083289166799161; _P.Pi12 = 0.0050000000000000322; _P.Pi22 = 0.035707999761085039;
	_P.tilt_max = 35.0 * M_PI / 180.0; _P.wmax = 10000.0 * 2 * M_PI / 60.0; _P.tau_m0 = 0.02;
	_P.vs = 3; _P.as = 5; _P.ws = 3; _P.als = 20; _P.rbf_w = 1;
	// [T; tau_FLU] = M * Omega^2, SIH rotor order 0 FR, 1 RL, 2 FL, 3 RR (FRD torques, then FLU)
	const double M[4][4] = {{k, k, k, k},
		{-L * k, L * k, L * k, -L * k},          // tau_x (same in FRD and FLU)
		{-L * k, L * k, -L * k, L * k},          // tau_y FLU = -tau_y FRD
		{-b, -b, b, b}};                         // tau_z FLU = -tau_z FRD
	memcpy(_P.M, M, sizeof(M));
	if (!clmrac::inv4(_P.M, _P.Minv)) { return false; }

	if (_ctrl == 0) { _C = clmrac::Config{1, 0, 0, 0, 0, 0, 0, 0.5, 0.05, 20, 60, 0, 0, 0, 1}; }
	else { _C = clmrac::Config{2, 0, 0, s_gain_o, 10.0 * s_gain_o, 0.25, 0.25, 2, 0.05, 20, 60, 1, 1, 1, 1}; }
	_C.tau_e = (_ctrl == 0) ? 0.0 : s_tau_e;

	_fp = fopen(_file, "w");
	if (!_fp) { PX4_ERR("cannot open %s", _file); return false; }
	fprintf(_fp, "t,px,py,pz,pdx,pdy,pdz,pex,pey,pez,vx,vy,vz,q0,q1,q2,q3,W1,W2,W3,W4,T,tx,ty,tz,cpu_us,dt_us,wnx,wny,wnz\n");
	return _gyro_sub.registerCallback();
}

void ClMrac::close_log()
{
	if (!_fp) { return; }
	fclose(_fp); _fp = nullptr;
	char sf[300]; snprintf(sf, sizeof(sf), "%s.summary", _file);
	FILE *s = fopen(sf, "w");
	if (s) {
		const double dWrms = std::sqrt(_dw2 / (double)(_ninc > 0 ? _ninc : 1) / 4.0);
		// cpu percentiles from histogram
		double p50 = 0, p99 = 0; long acc = 0;
		for (int i = 0; i < 2000; i++) { acc += (long)_cpu_hist[i]; if (p50 == 0 && acc >= _nstep / 2) p50 = (i + 0.5) * 0.05; if (p99 == 0 && acc >= (long)(0.99 * _nstep)) { p99 = (i + 0.5) * 0.05; break; } }
		fprintf(s, "ctrl,%d\nscenario,%d\ngroundtruth_state,%d\nsteps,%ld\nduration_s,%.3f\nRMSE5_m,%.6f\nTV,%.4f\ndWrms,%.5f\ncpu_mean_us,%.3f\ncpu_p50_us,%.3f\ncpu_p99_us,%.3f\ncpu_max_us,%.3f\ndWrms5,%.5f\n",
			_ctrl, _scen, (int)_gt, _nstep, _T, std::sqrt(_se5 / (double)(_n5 > 0 ? _n5 : 1)), _tv / _T, dWrms,
			_cpu_sum / (double)(_nstep > 0 ? _nstep : 1), p50, p99, _cpu_max, std::sqrt(_dw2_5 / (double)(_ninc5 > 0 ? _ninc5 : 1) / 4.0));
		fclose(s);
	}
}

void ClMrac::Run()
{
	if (should_exit()) { _gyro_sub.unregisterCallback(); exit_and_cleanup(); return; }

	vehicle_angular_velocity_s gyro;
	if (!_gyro_sub.update(&gyro)) { return; }
	_lpos_sub.update(&_lpos); _att_sub.update(&_att);
	_lpos_gt_sub.update(&_lpos_gt); _att_gt_sub.update(&_att_gt); _gyro_gt_sub.update(&_gyro_gt);

	const hrt_abstime now = gyro.timestamp_sample;
	const vehicle_local_position_s &lp = _gt ? _lpos_gt : _lpos;
	const vehicle_attitude_s &at = _gt ? _att_gt : _att;
	if (lp.timestamp == 0 || at.timestamp == 0 || _lpos_gt.timestamp == 0) { return; }

	// measured state in the z-up controller frame
	double y[13];
	{ const float p[3] = {lp.x, lp.y, lp.z}, v[3] = {lp.vx, lp.vy, lp.vz}; ned2zup(p, y); ned2zup(v, y + 3); }
	y[6] = at.q[0]; y[7] = at.q[1]; y[8] = -at.q[2]; y[9] = -at.q[3];
	y[10] = gyro.xyz[0]; y[11] = -gyro.xyz[1]; y[12] = -gyro.xyz[2];
	double pgt[3]; { const float p[3] = {_lpos_gt.x, _lpos_gt.y, _lpos_gt.z}; ned2zup(p, pgt); }

	if (_t0 == 0) {
		_t0 = now; _tlast = now;
		for (int i = 0; i < 3; i++) { _p_off[i] = y[i]; _pgt_off[i] = pgt[i]; }
		clmrac::init(_X, _P, _p_off, 0.0);
		PX4_INFO("cl_mrac: start ctrl=%d scen=%d T=%.1f gt=%d gain=%.0f tau_e=%.3f", _ctrl, _scen, _T, (int)_gt, s_gain_o, _C.tau_e);
	}
	const double t = 1e-6 * (double)(now - _t0);
	double dt = 1e-6 * (double)(now - _tlast); _tlast = now;
	if (dt < 2e-4 || dt > 0.02) { dt = 1e-3; }

	double ref[10]; clmrac::traj_ref(std::fmin(t, _T), _scen, ref);
	for (int i = 0; i < 3; i++) { ref[i] += _p_off[i]; }

	double Wc[4]; clmrac::Aux aux;
	const auto c0 = std::chrono::steady_clock::now();
	clmrac::step(_X, y, ref, _P, _C, dt, Wc, &aux);
	const double cpu = std::chrono::duration<double, std::micro>(std::chrono::steady_clock::now() - c0).count();

	actuator_motors_s m{};
	m.timestamp = hrt_absolute_time(); m.timestamp_sample = gyro.timestamp_sample;
	for (int i = 0; i < 12; i++) { m.control[i] = NAN; }
	const double wmax2 = _P.wmax * _P.wmax;
	for (int i = 0; i < 4; i++) { m.control[i] = (float)std::fmin(std::fmax(Wc[i] * Wc[i] / wmax2, 0.0), 1.0); }
	_motors_pub.publish(m);

	if (_done || t > _T) {
		if (!_done) { _done = true; close_log(); PX4_INFO("cl_mrac: run finished, log closed"); }
		return;
	}
	// statistics (per control sample, as in sim_run.m)
	if (_have_prev) {
		for (int i = 0; i < 4; i++) { const double d = Wc[i] - _Wprev[i]; _tv += std::fabs(d); _dw2 += d * d; if (t > 5.0) { _dw2_5 += d * d; } }
		_ninc++; if (t > 5.0) { _ninc5++; }
	}
	for (int i = 0; i < 4; i++) { _Wprev[i] = Wc[i]; } _have_prev = true;
	_nstep++; _cpu_sum += cpu; _cpu_max = std::fmax(_cpu_max, cpu);
	{ int bin = (int)(cpu / 0.05); if (bin > 1999) bin = 1999; if (bin < 0) bin = 0; _cpu_hist[bin] += 1; }
	double e2 = 0, pr[3];
	for (int i = 0; i < 3; i++) { pr[i] = pgt[i] - _pgt_off[i]; const double e = pr[i] - (ref[i] - _p_off[i]); e2 += e * e; }
	if (t > 5.0) { _se5 += e2; _n5++; }

	if ((_logdiv++ % 10) == 0 && _fp) {
		double vg[3]; { const float v[3] = {_lpos_gt.vx, _lpos_gt.vy, _lpos_gt.vz}; ned2zup(v, vg); }
		fprintf(_fp, "%.4f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.4f,%.4f,%.4f,%.6f,%.6f,%.6f,%.6f,%.3f,%.3f,%.3f,%.3f,%.4f,%.5f,%.5f,%.5f,%.3f,%.0f,%.5f,%.5f,%.5f\n",
			t, pr[0], pr[1], pr[2], ref[0] - _p_off[0], ref[1] - _p_off[1], ref[2] - _p_off[2],
			y[0] - _p_off[0], y[1] - _p_off[1], y[2] - _p_off[2], vg[0], vg[1], vg[2],
			(double)_att_gt.q[0], (double)_att_gt.q[1], -(double)_att_gt.q[2], -(double)_att_gt.q[3],
			Wc[0], Wc[1], Wc[2], Wc[3], aux.T, aux.tau[0], aux.tau[1], aux.tau[2], cpu, dt * 1e6,
			_X.Wo[0][0], _X.Wo[0][1], _X.Wo[0][2]);
	}
}

int ClMrac::task_spawn(int argc, char *argv[])
{
	int ctrl = 1, scen = 2; double T = 60; const char *file = "cl_mrac_log.csv"; bool gt = false;
	int ch; int myoptind = 1; const char *myoptarg = nullptr;
	while ((ch = px4_getopt(argc, argv, "c:s:T:f:gG:E:", &myoptind, &myoptarg)) != EOF) {
		switch (ch) {
		case 'c': ctrl = atoi(myoptarg); break;
		case 's': scen = atoi(myoptarg); break;
		case 'T': T = atof(myoptarg); break;
		case 'f': file = myoptarg; break;
		case 'g': gt = true; break;
		case 'G': s_gain_o = atof(myoptarg); break;
		case 'E': s_tau_e = 1e-3 * atof(myoptarg); break;
		default: return print_usage("unrecognized flag");
		}
	}
	ClMrac *instance = new ClMrac(ctrl, scen, T, file, gt);
	if (instance) {
		_object.store(instance); _task_id = task_id_is_work_queue;
		if (instance->init()) { return PX4_OK; }
	}
	delete instance; _object.store(nullptr); _task_id = -1;
	return PX4_ERROR;
}

int ClMrac::print_status()
{
	PX4_INFO("ctrl %d scen %d gain %.1f steps %ld done %d", _ctrl, _scen, s_gain_o, _nstep, (int)_done);
	return 0;
}

int ClMrac::print_usage(const char *reason)
{
	if (reason) { PX4_WARN("%s", reason); }
	PRINT_MODULE_DESCRIPTION("External LQR / CL-Both cascade controller.");
	PRINT_MODULE_USAGE_NAME("cl_mrac", "controller");
	PRINT_MODULE_USAGE_COMMAND("start");
	PRINT_MODULE_USAGE_DEFAULT_COMMANDS();
	return 0;
}

extern "C" __EXPORT int cl_mrac_main(int argc, char *argv[]) { return ClMrac::main(argc, argv); }
