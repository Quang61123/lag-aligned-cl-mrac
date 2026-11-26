// Replays MATLAB y/ref sequences through the C++ port and compares Wc.
#include "cl_mrac_core.hpp"
#include <cstdio>
#include <vector>
#include <string>
#include <fstream>
#include <sstream>
#include <chrono>
#include <algorithm>
using namespace clmrac;
static std::vector<std::vector<double>> readcsv(const char *f){std::ifstream in(f);std::string l;std::vector<std::vector<double>> D;
 while(std::getline(in,l)){std::stringstream s(l);std::string c;std::vector<double> r;while(std::getline(s,c,','))r.push_back(std::stod(c));D.push_back(r);}return D;}
int main(int argc,char**argv){
 Params P{}; P.m0=0.46800000000000003;P.g=9.8100000000000005;P.J0[0]=P.J0[1]=0.0048560000000000001;P.J0[2]=0.0088009999999999998;
 P.Ko[0]=4;P.Ko[1]=2.8301943396169817;P.Ki[0]=99.999999999999957;P.Ki[1]=14.142489172702259;
 P.Po12=0.12499999999999997;P.Po22=0.22083289166799161;P.Pi12=0.0050000000000000322;P.Pi22=0.035707999761085039;
 P.tilt_max=0.6108652381980153;P.wmax=1047.1975511965977;P.tau_m0=0.02;P.vs=3;P.as=5;P.ws=3;P.als=20;P.rbf_w=1;
 M_plus(2.9799999999999998e-06,1.14e-07,0.22500000000000001,P.M); inv4(P.M,P.Minv);
 Config L{1,0,0,0,0,0,0,0.5,0.05,20,60,0,0,0,1};
 Config B{2,0,0,1280,12800,0.25,0.25,2,0.05,20,60,1,1,1,1};
 const char* files[2]={"ref_lqr.csv","ref_clboth.csv"}; Config Cs[2]={L,B};
 std::string dir=argv[1];
 for(int c=0;c<2;c++){auto D=readcsv((dir+"/"+files[c]).c_str()); State x; double p0[3]={0,0,0}; init(x,P,p0,0.0);
  double maxe=0,maxrel=0; double t_us_max=0, t_sum=0; std::vector<double> tt;
  for(auto&r:D){double Wc[4]; auto t0=std::chrono::steady_clock::now(); step(x,&r[1],&r[14],P,Cs[c],1e-3,Wc); auto t1=std::chrono::steady_clock::now();
   double us=std::chrono::duration<double,std::micro>(t1-t0).count(); tt.push_back(us);
   for(int i=0;i<4;i++){double e=std::fabs(Wc[i]-r[24+i]); maxe=std::max(maxe,e);} }
  std::sort(tt.begin(),tt.end()); double mean=0; for(double v:tt)mean+=v; mean/=tt.size();
  printf("%s: steps=%zu max|dWc|=%.3e rad/s  step time mean=%.2f us median=%.2f p99=%.2f\n",files[c],D.size(),maxe,mean,tt[tt.size()/2],tt[tt.size()*99/100]);}
}
