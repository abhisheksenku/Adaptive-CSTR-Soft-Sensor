%% COMPARATIVE EVALUATION OF STATIC AND ADAPTIVE GPR
clc;

%% 1. Load experiment results
dataFolder = 'D:\Projects\softsensor\data';
figureFolder = 'D:\Projects\softsensor\results\figures';
metricsFolder = 'D:\Projects\softsensor\results\metrics';

if ~exist(figureFolder, 'dir')
    mkdir(figureFolder);
end

if ~exist(metricsFolder, 'dir')
    mkdir(metricsFolder);
end

S = load(fullfile(dataFolder, ...
    'CSTR_Static_GPR_Results.mat'), 'results');

A = load(fullfile(dataFolder, ...
    'CSTR_Adaptive_GPR_Results.mat'), ...
    'adaptive', 'comparison', 'predictionTable');

staticResults = S.results;
adaptive = A.adaptive;
comparison = A.comparison;
P = A.predictionTable;

timeHours = P.SampleTime / 3600;

actual = P.Actual_CA;
staticPrediction = P.Static_Prediction;
adaptivePrediction = P.Adaptive_Prediction;

%% 2. Calculate percentage improvements
metrics.Static_RMSE = comparison.Static_RMSE;
metrics.Adaptive_RMSE = comparison.Adaptive_RMSE;

metrics.Static_MAE = comparison.Static_MAE;
metrics.Adaptive_MAE = comparison.Adaptive_MAE;

metrics.Static_R2 = comparison.Static_R2;
metrics.Adaptive_R2 = comparison.Adaptive_R2;

metrics.RMSE_Improvement_Percent = ...
    100 * (metrics.Static_RMSE - metrics.Adaptive_RMSE) ...
    / metrics.Static_RMSE;

metrics.MAE_Improvement_Percent = ...
    100 * (metrics.Static_MAE - metrics.Adaptive_MAE) ...
    / metrics.Static_MAE;

%% 3. Calculate approximate 95% prediction interval coverage
staticStd = staticResults.prediction_std(:);
adaptiveStd = adaptive.prediction_std(:);

staticLower = staticPrediction - 1.96 * staticStd;
staticUpper = staticPrediction + 1.96 * staticStd;

adaptiveLower = adaptivePrediction - 1.96 * adaptiveStd;
adaptiveUpper = adaptivePrediction + 1.96 * adaptiveStd;

metrics.Static_Coverage_Percent = ...
    100 * mean(actual >= staticLower & actual <= staticUpper);

metrics.Adaptive_Coverage_Percent = ...
    100 * mean(actual >= adaptiveLower & actual <= adaptiveUpper);

metrics.Static_Mean_Interval_Width = ...
    mean(staticUpper - staticLower);

metrics.Adaptive_Mean_Interval_Width = ...
    mean(adaptiveUpper - adaptiveLower);

%% 4. Plot actual vs predicted concentration
fig = figure('Name', 'Static vs Adaptive Predictions');

plot(timeHours, actual, '-o', ...
    'LineWidth', 1.8, 'MarkerSize', 5);
hold on;

plot(timeHours, staticPrediction, '--s', ...
    'LineWidth', 1.5, 'MarkerSize', 5);

plot(timeHours, adaptivePrediction, '-.^', ...
    'LineWidth', 1.5, 'MarkerSize', 5);

xlabel('Simulation time (hours)');
ylabel('Reactor concentration (kmol/m^3)');
title('Static vs Adaptive GPR Soft Sensor');

legend('Actual', 'Static GPR', 'Adaptive GPR', ...
    'Location', 'best');

grid on;

exportgraphics(fig, ...
    fullfile(figureFolder, 'Prediction_Comparison.png'), ...
    'Resolution', 300);

%% 5. Plot prediction errors
fig = figure('Name', 'Prediction Errors');

plot(timeHours, actual - staticPrediction, '--s', ...
    'LineWidth', 1.5, 'MarkerSize', 5);
hold on;

plot(timeHours, actual - adaptivePrediction, '-.^', ...
    'LineWidth', 1.5, 'MarkerSize', 5);

yline(0, ':');

xlabel('Simulation time (hours)');
ylabel('Prediction error (kmol/m^3)');
title('Static vs Adaptive Prediction Errors');

legend('Static GPR', 'Adaptive GPR', ...
    'Zero error', 'Location', 'best');

grid on;

exportgraphics(fig, ...
    fullfile(figureFolder, 'Prediction_Errors.png'), ...
    'Resolution', 300);

%% 6. Plot adaptive prediction uncertainty
fig = figure('Name', 'Adaptive Prediction Uncertainty');

errorbar(timeHours, adaptivePrediction, ...
    1.96 * adaptiveStd, 'o-', ...
    'LineWidth', 1.5, 'MarkerSize', 5);

hold on;

plot(timeHours, actual, 's--', ...
    'LineWidth', 1.5, 'MarkerSize', 5);

xlabel('Simulation time (hours)');
ylabel('Reactor concentration (kmol/m^3)');
title('Adaptive GPR Approximate 95% Prediction Intervals');

legend('Adaptive prediction and interval', ...
    'Actual concentration', 'Location', 'best');

grid on;

exportgraphics(fig, ...
    fullfile(figureFolder, 'Adaptive_Uncertainty.png'), ...
    'Resolution', 300);

%% 7. Plot available training samples
fig = figure('Name', 'Adaptive Training Samples');

stairs(timeHours, P.TrainingSamples, ...
    '-o', 'LineWidth', 1.8, 'MarkerSize', 5);

xlabel('Simulation time (hours)');
ylabel('Available training samples');
title('Adaptive GPR Training Data Growth');

grid on;

exportgraphics(fig, ...
    fullfile(figureFolder, 'Training_Data_Growth.png'), ...
    'Resolution', 300);

%% 8. Display evaluation metrics
fprintf('\n========================================\n');
fprintf('COMPARATIVE EVALUATION\n');
fprintf('========================================\n');

fprintf('\nRMSE improvement: %.2f%%\n', ...
    metrics.RMSE_Improvement_Percent);

fprintf('MAE improvement: %.2f%%\n', ...
    metrics.MAE_Improvement_Percent);

fprintf('\nStatic GPR approximate interval coverage: %.2f%%\n', ...
    metrics.Static_Coverage_Percent);

fprintf('Adaptive GPR approximate interval coverage: %.2f%%\n', ...
    metrics.Adaptive_Coverage_Percent);

fprintf('\nStatic mean interval width: %.4f\n', ...
    metrics.Static_Mean_Interval_Width);

fprintf('Adaptive mean interval width: %.4f\n', ...
    metrics.Adaptive_Mean_Interval_Width);

%% 9. Save metrics
save(fullfile(metricsFolder, ...
    'Static_Adaptive_Comparison.mat'), ...
    'metrics', 'comparison', 'P');

writetable(P, fullfile(metricsFolder, ...
    'Static_Adaptive_Predictions.csv'));

fprintf('\nFigures saved in:\n%s\n', figureFolder);

fprintf('\nMetrics saved in:\n%s\n', metricsFolder);

fprintf('\nCOMPARATIVE EVALUATION COMPLETED\n');
fprintf('========================================\n');