function unified_fixed_tables()
% Fixed table structures; measured numbers resolve through results_macros.tex.
folder=review_latex_dir();
f=fopen(fullfile(folder,'unified_parameters.tex'),'w');assert(f>=0);cl=onCleanup(@()fclose(f));
lines={
'\begin{table}[!t]';
'\centering\setlength{\tabcolsep}{1.8pt}\caption{Quadrotor parameters and assumptions}\label{tab:params}';
'\renewcommand{\arraystretch}{1.1}\footnotesize';
'\begin{tabular}{@{}llc@{}}';
'\toprule';
'Parameter & Value & Source\\ \midrule';
'$m$ & 0.468\,kg & Madebo et al.\ (2024)\\';
'$l$ & 0.225\,m & Madebo et al.\ (2024)\\';
'$\Omega_{\max}$ & 1047\,rad/s (10\,000 rpm) & Madebo et al.\ (2024)\\';
'$k$ & $2.98\times10^{-6}$\,N\,s$^2$ & \cite{luukkonen2011}\\';
'$b$ & $1.14\times10^{-7}$\,N\,m\,s$^2$ & \cite{luukkonen2011}\\';
'$J$ & diag(4.856, 4.856, 8.801)$\times10^{-3}$\,kg\,m$^2$ & \cite{luukkonen2011}\\';
'$I_M$, $c_d$ & $3.357\times10^{-5}$\,kg\,m$^2$, 0.25\,kg/s & \cite{luukkonen2011}\\';
'$c_a$, $\tau_m$ & $10^{-3}$\,N\,m\,s, 20\,ms & assumed\\';
'Sensor noise (std) & $p$: 1\,cm, $v$: 2\,cm/s, & assumed\\';
' & att.: 5\,mrad, gyro: 0.01\,rad/s & \\';
'Sampling, solver & 1\,kHz, RK4 & assumed\\ \bottomrule';
'\end{tabular}';
'\end{table}';
};for j=1:numel(lines),fprintf(f,'%s\n',lines{j});end;clear cl
f=fopen(fullfile(folder,'unified_scenarios.tex'),'w');assert(f>=0);cl=onCleanup(@()fclose(f));
lines={
'\begin{table}[!t]';
'\centering\caption{Simulation scenarios (D: design, V: evaluation, C: constraint)}\label{tab:scen}';
'\renewcommand{\arraystretch}{1.08}\footnotesize';
'\begin{tabular}{@{}>{\raggedright\arraybackslash}p{0.75cm}>{\raggedright\arraybackslash}p{3.1cm}>{\raggedright\arraybackslash}p{3.6cm}@{}}';
'\toprule';
' & Trajectory & Changes / disturbances / noise\\ \midrule';
'S1 V & helix of Madebo et al.\ (2024) & nominal\\';
'S2 D & photography path, 9\,m, 2\,m/s & nominal\\';
'S3 D & helix & $J=2J_0$, $c_d=(1+0.1t)c_{d0}$, $c_a=(1+0.01t)c_{a0}$ Madebo et al.\ (2024)\\';
'S4 D & photography path & forces/torques with $\sin3t$, $\sin0.03t$ Madebo et al.\ (2024), gust at 10\,s\\';
'S5 V & photography path & S3 changes, $m=1.2m_0$, S4 disturbances, noise\\';
'S6 V & 1\,m set-point step & nominal\\';
'S7 C & noisy set-point & 1\,m step on each axis; activity constraint\\';
'S8 V & figure-eight, 5\,m, yaw $0.3\sin0.2t$ & $m=1.1m_0$, $J=1.5J_0$, $1.5\times$ dist., $\sin2t$, gust at 20\,s ($-$), noise\\';
'S9 V & photography path & $m=0.9m_0$, $J=1.5J_0$, $c_d=2c_{d0}$, $1.5\times$ dist., $\sin5t$, gust at 25\,s ($-$), noise\\';
'S10 V & fast helix, $r=2$\,m, 0.6\,rad/s & $m=1.15m_0$, $J=2.5J_0$, growing drag, $0.8\times$ dist., $\sin4t$, gust at 15\,s, noise\\ \bottomrule';
'\end{tabular}';
'\end{table}';
};for j=1:numel(lines),fprintf(f,'%s\n',lines{j});end;clear cl
f=fopen(fullfile(folder,'unified_gain.tex'),'w');assert(f>=0);cl=onCleanup(@()fclose(f));
lines={
'\begin{table}[!t]';
'\centering\caption{Gain--accuracy trade-off: S4 tracking and $d^{\rm phys}$-estimation error, noisy set-point activity (S7) versus $\gamma_o$ ($\gamma_i=10\gamma_o$, other parameters as tuned)}\label{tab:gain}';
'\renewcommand{\arraystretch}{1.1}\footnotesize';
'\begin{tabular}{@{}llccccc@{}}';
'\toprule';
' & $\gamma_o$ & 40 & 160 & 640 & 2560 & 5120\\ \midrule';
'\multirow{2}{*}{RMSE$_5$ (mm)} & CL-att & \val{gt40}{CL-att}{RMSE5} & \val{gt160}{CL-att}{RMSE5} & \val{gt640}{CL-att}{RMSE5} & \val{gt2560}{CL-att}{RMSE5} & \val{gt5120}{CL-att}{RMSE5}\\';
' & CL-Both & \val{gt40}{PROPOSED}{RMSE5} & \val{gt160}{PROPOSED}{RMSE5} & \val{gt640}{PROPOSED}{RMSE5} & \val{gt2560}{PROPOSED}{RMSE5} & \val{gt5120}{PROPOSED}{RMSE5}\\';
'\multirow{2}{*}{$\hat d$ error (m/s$^2$)} & CL-att & \val{gt40}{CL-att}{DHATP} & \val{gt160}{CL-att}{DHATP} & \val{gt640}{CL-att}{DHATP} & \val{gt2560}{CL-att}{DHATP} & \val{gt5120}{CL-att}{DHATP}\\';
' & CL-Both & \val{gt40}{PROPOSED}{DHATP} & \val{gt160}{PROPOSED}{DHATP} & \val{gt640}{PROPOSED}{DHATP} & \val{gt2560}{PROPOSED}{DHATP} & \val{gt5120}{PROPOSED}{DHATP}\\';
'\multirow{2}{*}{$\Delta\Omega$ S7 (rad/s)} & CL-att & \val{gt40}{CL-att}{DW} & \val{gt160}{CL-att}{DW} & \val{gt640}{CL-att}{DW} & \val{gt2560}{CL-att}{DW} & \val{gt5120}{CL-att}{DW}\\';
' & CL-Both & \val{gt40}{PROPOSED}{DW} & \val{gt160}{PROPOSED}{DW} & \val{gt640}{PROPOSED}{DW} & \val{gt2560}{PROPOSED}{DW} & \val{gt5120}{PROPOSED}{DW}\\ \bottomrule';
'\multicolumn{7}{@{}l}{\footnotesize Budget: $\Delta\Omega\le$~\val{tune}{all}{budget}\,rad/s in S7.}';
'\end{tabular}';
'\end{table}';
};for j=1:numel(lines),fprintf(f,'%s\n',lines{j});end;clear cl
f=fopen(fullfile(folder,'unified_motorlag.tex'),'w');assert(f>=0);cl=onCleanup(@()fclose(f));
lines={
'\begin{table}[!t]';
'\centering\caption{RMSE$_5$ in S4 (mm) versus the plant motor time constant (controllers assume 20\,ms)}\label{tab:taum}';
'\renewcommand{\arraystretch}{1.1}\footnotesize';
'\begin{tabular}{@{}lccccc@{}}';
'\toprule';
'$\tau_m$ (ms) & 10 & 20 & 40 & 60 & 80\\ \midrule';
'MRAC     & \val{tm10}{MRAC}{RMSE5} & \val{tm20}{MRAC}{RMSE5} & \val{tm40}{MRAC}{RMSE5} & \val{tm60}{MRAC}{RMSE5} & \val{tm80}{MRAC}{RMSE5}\\';
'NN-MRAC  & \val{tm10}{NN-MRAC}{RMSE5} & \val{tm20}{NN-MRAC}{RMSE5} & \val{tm40}{NN-MRAC}{RMSE5} & \val{tm60}{NN-MRAC}{RMSE5} & \val{tm80}{NN-MRAC}{RMSE5}\\';
'CL-ucmd  & \val{tm10}{CL-ucmd}{RMSE5} & \val{tm20}{CL-ucmd}{RMSE5} & \val{tm40}{CL-ucmd}{RMSE5} & \val{tm60}{CL-ucmd}{RMSE5} & \val{tm80}{CL-ucmd}{RMSE5}\\';
'CL-att   & \val{tm10}{CL-att}{RMSE5} & \val{tm20}{CL-att}{RMSE5} & \val{tm40}{CL-att}{RMSE5} & \val{tm60}{CL-att}{RMSE5} & \val{tm80}{CL-att}{RMSE5}\\';
'CL-Both & \val{tm10}{PROPOSED}{RMSE5} & \val{tm20}{PROPOSED}{RMSE5} & \val{tm40}{PROPOSED}{RMSE5} & \val{tm60}{PROPOSED}{RMSE5} & \val{tm80}{PROPOSED}{RMSE5}\\ \bottomrule';
'\end{tabular}';
'\end{table}';
};for j=1:numel(lines),fprintf(f,'%s\n',lines{j});end;clear cl
f=fopen(fullfile(folder,'unified_sampling.tex'),'w');assert(f>=0);cl=onCleanup(@()fclose(f));
lines={
'\begin{table}[!t]';
'\centering\caption{Controller sampling period (gains tuned at 1\,ms): RMSE$_5$ (mm) and rotor-command total variation TV ((rad/s)/s) of seed-1 CL-Both; randomised S4 runs with noise}\label{tab:ts}';
'\renewcommand{\arraystretch}{1.1}\footnotesize';
'\setlength{\tabcolsep}{4pt}';
'\begin{tabular}{@{}ccccccc@{}}';
'\toprule';
' & \multicolumn{3}{c}{CL-Both} & \multicolumn{3}{c}{MC S4, median / wins}\\';
'\cmidrule(lr){2-4}\cmidrule(l){5-7}';
'$T_s$ (ms) & S2 & S4 & TV S4 & CL-Both & CL-att & wins$^\ast$\\ \midrule';
'1 & \val{ts1S2}{PROPOSED}{RMSE5} & \val{ts1S4}{PROPOSED}{RMSE5} & \val{ts1S4}{PROPOSED}{TV} & \val{tsmc1}{PROPOSED}{med} & \val{tsmc1}{CL-att}{med} & \val{MCS4}{CL-att}{wins}\\';
'2 & \val{ts2S2}{PROPOSED}{RMSE5} & \val{ts2S4}{PROPOSED}{RMSE5} & \val{ts2S4}{PROPOSED}{TV} & \val{tsmc2}{PROPOSED}{med} & \val{tsmc2}{CL-att}{med} & \val{tsmc2}{CL-att}{wins}\\';
'4 & \val{ts4S2}{PROPOSED}{RMSE5} & \val{ts4S4}{PROPOSED}{RMSE5} & \val{ts4S4}{PROPOSED}{TV} & \val{tsmc4}{PROPOSED}{med} & \val{tsmc4}{CL-att}{med} & \val{tsmc4}{CL-att}{wins}\\';
'\bottomrule';
'\multicolumn{7}{@{}l}{\footnotesize $^\ast$runs (of \val{MC}{all}{N}) in which CL-Both is better than CL-att.}';
'\end{tabular}';
'\end{table}';
};for j=1:numel(lines),fprintf(f,'%s\n',lines{j});end;clear cl
end
