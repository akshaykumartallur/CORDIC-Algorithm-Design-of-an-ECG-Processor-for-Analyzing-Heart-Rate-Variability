clc;
clear;
close all;

fs = 360;

% Load ECG
ecg = load('232_ecg_60s.txt');
ecg = ecg(:);

%% ---------- Pan-Tompkins ----------
[qrs_amp_raw, qrs_i_raw, delay] = pan_tompkin(ecg, fs, 0);

RR_pt = diff(qrs_i_raw)/fs*1000;

RR_pt = RR_pt(RR_pt > 300 & RR_pt < 2000);

%% ---------- HRV Metrics ----------
RMSSD_pt = sqrt(mean(diff(RR_pt).^2));
SDNN_pt  = std(RR_pt);
pNN50_pt = sum(abs(diff(RR_pt)) > 50)/length(RR_pt)*100;

Mean_RR = mean(RR_pt);
Avg_BPM = 60000/Mean_RR;

%% ---------- Disease Classification ----------
if Avg_BPM < 60
    disease = "Bradycardia";
elseif Avg_BPM > 90
    disease = "Tachycardia";
else
    disease = "Normal";
end

fprintf('\n--- Pan Tompkins HRV ---\n');
fprintf('RMSSD : %.2f ms\n', RMSSD_pt);
fprintf('SDNN  : %.2f ms\n', SDNN_pt);
fprintf('pNN50 : %.2f %%\n', pNN50_pt);

fprintf('\n==== PAN TOMPKINS RESULTS ====\n');
fprintf('R-peaks : %d\n', length(qrs_i_raw));
fprintf('Mean RR : %d ms\n', round(Mean_RR));
fprintf('Avg BPM : %d\n', round(Avg_BPM));
fprintf('Disease Classification : %s\n\n', disease);

%% ---------- Save RR intervals ----------
writematrix(RR_pt,'RR_pt.txt');

disp('RR_pt.txt saved.')