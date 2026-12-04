clc;
clear;
close all;

%% ==========================================
% Load R-peak files
%% ==========================================
fpga_rpeaks = load('fpga_rpeaks.txt');

pan_rpeaks  = load('pan_tompkins_rpeaks.txt');

fpga_rpeaks = fpga_rpeaks(:);
pan_rpeaks  = pan_rpeaks(:);

%% ==========================================
% Match lengths
%% ==========================================
N = min(length(fpga_rpeaks), length(pan_rpeaks));

fpga_rpeaks = fpga_rpeaks(1:N);
pan_rpeaks  = pan_rpeaks(1:N);

%% ==========================================
% Compute Bland-Altman values
%% ==========================================
mean_vals = (fpga_rpeaks + pan_rpeaks) / 2;

diff_vals = fpga_rpeaks - pan_rpeaks;

bias = mean(diff_vals);

sd_diff = std(diff_vals);

loa_upper = bias + 1.96 * sd_diff;
loa_lower = bias - 1.96 * sd_diff;

%% ==========================================
% Bland-Altman Plot
%% ==========================================
figure;

scatter(mean_vals, diff_vals, 40, 'filled');

hold on;

yline(bias, 'r', 'LineWidth', 2);

yline(loa_upper, '--k', 'LineWidth', 2);

yline(loa_lower, '--k', 'LineWidth', 2);

grid on;

xlabel('Mean of FPGA and Pan-Tompkins R-peak Locations');

ylabel('Difference (FPGA - PanTompkins)');

title('Bland-Altman Plot for R-Peak Detection');

legend( ...
    'R-Peak Comparisons', ...
    sprintf('Bias = %.2f', bias), ...
    sprintf('+1.96 SD = %.2f', loa_upper), ...
    sprintf('-1.96 SD = %.2f', loa_lower), ...
    'Location', 'best');

%% ==========================================
% Print statistics
%% ==========================================
fprintf('\n=====================================\n');
fprintf(' Bland-Altman Statistics\n');
fprintf('=====================================\n');

fprintf('Total Compared Peaks : %d\n', N);

fprintf('Bias                 : %.4f samples\n', bias);

fprintf('Std Deviation        : %.4f samples\n', sd_diff);

fprintf('Upper LoA            : %.4f\n', loa_upper);

fprintf('Lower LoA            : %.4f\n', loa_lower);

fprintf('=====================================\n');

%% ==========================================
% Optional: Error Histogram
%% ==========================================
figure;

histogram(diff_vals);

grid on;

xlabel('FPGA - PanTompkins Difference');

ylabel('Count');

title('Histogram of R-Peak Detection Error');