%% GENERATE_RESEARCH_FIGURES
% Research:
% Adaptive Machine Learning-Based Soft Sensor for Nonlinear CSTRs
% Under Concept Drift and Delayed Laboratory Measurements
%
% Generates seven publication-quality figures from existing results.
% No simulations or model training are performed.
%
% Output:
% results/figures/*.png  (300 DPI)
% results/figures/*.fig  (editable MATLAB figures)

clear;
clc;
close all;

%% 1. PROJECT PATHS

projectRoot = 'D:\Projects\softsensor';
dataDir = fullfile(projectRoot, 'data');
resultsDir = fullfile(projectRoot, 'results');
figureDir = fullfile(resultsDir, 'figures');

if ~exist(figureDir, 'dir')
    mkdir(figureDir);
end

fprintf('\n============================================\n');
fprintf('CSTR RESEARCH FIGURE GENERATION\n');
fprintf('============================================\n');

%% 2. LOAD EXISTING RESULTS

driftFile = fullfile(dataDir, 'CSTR_Concept_Drift.mat');

repeatedFile = fullfile(dataDir, ...
    'CSTR_Repeated_Catalyst_ML_Results.mat');

noiseFile = fullfile(dataDir, ...
    'CSTR_Noise_Robustness_ML_Results.mat');

delayFile = fullfile(dataDir, ...
    'CSTR_Delay_Sensitivity_Results_v2.mat');

catalystFile = fullfile(dataDir, ...
    'CSTR_Catalyst_Sensitivity.mat');

requiredFiles = {
    driftFile
    repeatedFile
    noiseFile
    delayFile
    catalystFile
};

for k = 1:numel(requiredFiles)
    if ~isfile(requiredFiles{k})
        error('Required file not found: %s', requiredFiles{k});
    end
end

D = load(driftFile);
R = load(repeatedFile);
N = load(noiseFile);
L = load(delayFile);
C = load(catalystFile);

drift = D.drift;

aggregate = R.aggregateTable;
perRun = R.perRunTable;
statistics = R.statisticalTable;

noiseSummary = N.summaryTable;
delaySummary = L.summaryTable;
catalystSummary = C.summary;

fprintf('All result files loaded successfully.\n');

%% 3. GLOBAL FIGURE SETTINGS

set(groot, 'defaultFigureColor', 'w');
set(groot, 'defaultAxesFontName', 'Times New Roman');
set(groot, 'defaultTextFontName', 'Times New Roman');
set(groot, 'defaultAxesFontSize', 11);
set(groot, 'defaultTextFontSize', 11);
set(groot, 'defaultAxesLineWidth', 1.0);
set(groot, 'defaultLineLineWidth', 1.8);

%% FIGURE 1: CATALYST CONCEPT DRIFT

fprintf('\nGenerating Figure 1: Concept drift...\n');

timeHours = drift.time / 3600;

fig1 = figure('Name', 'Catalyst Concept Drift', ...
    'Position', [100 100 1100 650]);

yyaxis left

plot(timeHours, drift.catalyst_activity, ...
    'LineWidth', 2.2);

ylabel('Catalyst Activity');

ylim([0.5 1.05]);

yyaxis right

plot(timeHours, drift.true_CA, ...
    'LineWidth', 1.8);

hold on;

plot(timeHours, drift.CA_reference, ...
    '--', 'LineWidth', 1.5);

ylabel('Reactant Concentration, C_A (kmol/m^3)');

xlabel('Simulation Time (hours)');

title('Catalyst Deactivation and Reactor Concentration');

legend('Catalyst Activity', ...
    'Actual C_A', ...
    'Reference C_A', ...
    'Location', 'best');

grid on;
box on;

saveFigure(fig1, figureDir, 'Figure_01_Concept_Drift');

%% FIGURE 2: STATIC VS ADAPTIVE PREDICTIONS

fprintf('Generating Figure 2: Soft sensor predictions...\n');

% Select the first available 40% degradation run.
idxD4 = find(perRun.Degradation_Percent == 40, 1, 'first');

if isempty(idxD4)
    error('No 40%% degradation run found in perRunTable.');
end

runNumber = perRun.Run(idxD4);

% perRunResults and perRunTable share the same row order.
predictionRun = R.perRunResults(idxD4);

fprintf('Selected prediction run: %s\n', string(runNumber));

sampleTimeHours = predictionRun.Sample_Times / 3600;

fig2 = figure('Name', 'Static and Adaptive Predictions', ...
    'Position', [100 100 1100 650]);

plot(sampleTimeHours, predictionRun.True_CA, ...
    'k-', 'LineWidth', 2.0);

hold on;

plot(sampleTimeHours, predictionRun.Static_Prediction, ...
    '--', 'LineWidth', 1.7);

plot(sampleTimeHours, predictionRun.Adaptive_Prediction, ...
    '-', 'LineWidth', 1.7);

xlabel('Simulation Time (hours)');
ylabel('Reactant Concentration, C_A (kmol/m^3)');

title(sprintf(['Static and Adaptive GPR Predictions ' ...
    '(40%% Degradation, %s)'], char(string(runNumber))));

legend('Actual C_A', ...
    'Static GPR', ...
    'Adaptive GPR', ...
    'Location', 'best');

grid on;
box on;

saveFigure(fig2, figureDir, 'Figure_02_Soft_Sensor_Predictions');

%% FIGURE 3: NOISE ROBUSTNESS

fprintf('Generating Figure 3: Noise robustness...\n');

noiseNames = string(noiseSummary.NoiseCondition);

staticNoiseRMSE = noiseSummary.Static_RMSE;
adaptiveNoiseRMSE = noiseSummary.Adaptive_RMSE;

fig3 = figure('Name', 'Noise Robustness', ...
    'Position', [100 100 950 600]);

noiseValues = [staticNoiseRMSE, adaptiveNoiseRMSE];

bar(noiseValues, 'grouped');

set(gca, ...
    'XTick', 1:numel(noiseNames), ...
    'XTickLabel', noiseNames);

xlabel('Measurement Noise Condition');
ylabel('RMSE (kmol/m^3)');

title('Soft Sensor Performance Under Measurement Noise');

legend('Static GPR', 'Adaptive GPR', ...
    'Location', 'northwest');

grid on;
box on;

saveFigure(fig3, figureDir, 'Figure_03_Noise_Robustness');

%% FIGURE 4: LABORATORY REPORTING DELAY SENSITIVITY

fprintf('Generating Figure 4: Delay sensitivity...\n');

delayMinutes = delaySummary.Delay_Minutes;

fig4 = figure('Name', 'Laboratory Delay Sensitivity', ...
    'Position', [100 100 950 600]);

plot(delayMinutes, delaySummary.Static_RMSE, ...
    'o--', 'LineWidth', 1.8, 'MarkerSize', 8);

hold on;

plot(delayMinutes, delaySummary.Adaptive_RMSE, ...
    's-', 'LineWidth', 2.0, 'MarkerSize', 8);

xlabel('Laboratory Reporting Delay (minutes)');
ylabel('RMSE (kmol/m^3)');

title('Effect of Delayed Laboratory Measurements');

legend('Static GPR', 'Adaptive GPR', ...
    'Location', 'northwest');

xticks(delayMinutes);
grid on;
box on;

saveFigure(fig4, figureDir, 'Figure_04_Delay_Sensitivity');

%% FIGURE 5: PERFORMANCE IMPROVEMENT VS CATALYST DEGRADATION

fprintf('Generating Figure 5: Catalyst degradation sensitivity...\n');

degradation = aggregate.Degradation_Percent;

rmseImprovement = aggregate.RMSE_Improvement_Mean_Percent;
maeImprovement = aggregate.MAE_Improvement_Mean_Percent;

fig5 = figure('Name', 'Catalyst Degradation Improvement', ...
    'Position', [100 100 950 600]);

plot(degradation, rmseImprovement, ...
    'o-', 'LineWidth', 2.0, 'MarkerSize', 8);

hold on;

plot(degradation, maeImprovement, ...
    's-', 'LineWidth', 2.0, 'MarkerSize', 8);

xlabel('Catalyst Activity Degradation (%)');
ylabel('Performance Improvement (%)');

title('Adaptive GPR Improvement Across Degradation Levels');

legend('RMSE Improvement', 'MAE Improvement', ...
    'Location', 'northwest');

xticks(degradation);
grid on;
box on;

saveFigure(fig5, figureDir, ...
    'Figure_05_Catalyst_Degradation_Improvement');

%% FIGURE 6: REPEATED EXPERIMENTS WITH STANDARD DEVIATION

fprintf('Generating Figure 6: Repeated-run performance...\n');

staticMean = aggregate.Static_RMSE_Mean;
staticSD = aggregate.Static_RMSE_SD;

adaptiveMean = aggregate.Adaptive_RMSE_Mean;
adaptiveSD = aggregate.Adaptive_RMSE_SD;

fig6 = figure('Name', 'Repeated Experiment Performance', ...
    'Position', [100 100 1050 650]);

hold on;

errorbar(degradation, staticMean, staticSD, ...
    'o--', 'LineWidth', 1.8, 'MarkerSize', 8, ...
    'CapSize', 9);

errorbar(degradation, adaptiveMean, adaptiveSD, ...
    's-', 'LineWidth', 2.0, 'MarkerSize', 8, ...
    'CapSize', 9);

xlabel('Catalyst Activity Degradation (%)');
ylabel('RMSE (kmol/m^3)');

title('Repeated-Run Soft Sensor Performance');

legend('Static GPR (Mean \pm SD)', ...
    'Adaptive GPR (Mean \pm SD)', ...
    'Location', 'northwest');

xticks(degradation);
grid on;
box on;

saveFigure(fig6, figureDir, ...
    'Figure_06_Repeated_Run_Performance');

%% FIGURE 7: PAIRED STATISTICAL COMPARISON

fprintf('Generating Figure 7: Statistical comparison...\n');

meanDifference = statistics.Mean_RMSE_Difference;
lowerCI = statistics.CI95_Lower;
upperCI = statistics.CI95_Upper;

lowerError = meanDifference - lowerCI;
upperError = upperCI - meanDifference;

fig7 = figure('Name', 'Paired Statistical Comparison', ...
    'Position', [100 100 1050 650]);

errorbar(degradation, meanDifference, ...
    lowerError, upperError, ...
    'o', 'LineWidth', 2.0, ...
    'MarkerSize', 8, 'CapSize', 10);

hold on;

yline(0, '--k', 'No Improvement', ...
    'LineWidth', 1.2);

xlabel('Catalyst Activity Degradation (%)');

ylabel('Paired RMSE Reduction (kmol/m^3)');

title('Paired RMSE Reduction with 95% Confidence Intervals');

xticks(degradation);

grid on;
box on;

% Annotate statistical significance.
for k = 1:numel(degradation)

    pValue = statistics.Paired_T_Test_p(k);

    text(degradation(k), upperCI(k) * 1.08, ...
        sprintf('p = %.2g', pValue), ...
        'HorizontalAlignment', 'center', ...
        'FontSize', 9);

end

saveFigure(fig7, figureDir, ...
    'Figure_07_Paired_Statistical_Comparison');

%% 4. EXPORT SUMMARY

fprintf('\n============================================\n');
fprintf('FIGURE GENERATION COMPLETED\n');
fprintf('============================================\n');

figureFiles = {
    'Figure_01_Concept_Drift'
    'Figure_02_Soft_Sensor_Predictions'
    'Figure_03_Noise_Robustness'
    'Figure_04_Delay_Sensitivity'
    'Figure_05_Catalyst_Degradation_Improvement'
    'Figure_06_Repeated_Run_Performance'
    'Figure_07_Paired_Statistical_Comparison'
};

for k = 1:numel(figureFiles)
    fprintf('%d. %s\n', k, figureFiles{k});
end

fprintf('\nOutput directory:\n%s\n', figureDir);

fprintf('\nPNG resolution: 300 DPI\n');
fprintf('MATLAB FIG files: Saved for future editing\n');

%% LOCAL FUNCTION: SAVE FIGURE

function saveFigure(fig, outputDir, fileName)

    pngPath = fullfile(outputDir, [fileName '.png']);
    figPath = fullfile(outputDir, [fileName '.fig']);
    disableDefaultInteractivity(findall(fig,'Type','axes'));
    exportgraphics(fig, pngPath, 'Resolution', 300);

    savefig(fig, figPath);

    fprintf('Saved: %s\n', fileName);

end