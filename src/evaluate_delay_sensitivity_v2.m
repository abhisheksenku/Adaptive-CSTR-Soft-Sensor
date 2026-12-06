%% IMPROVED LABORATORY DELAY SENSITIVITY EXPERIMENT
% Sampling interval: 10 minutes
% Reporting delays: 0, 10, 20, 40, 60 minutes
% Models: Static GPR vs Adaptive GPR

clear;
clc;

fprintf('\n============================================\n');
fprintf('IMPROVED LABORATORY DELAY SENSITIVITY\n');
fprintf('============================================\n');

%% 1. LOAD EXISTING SIMULATION DATA

dataPath = 'D:\Projects\softsensor\data';

load(fullfile(dataPath, ...
    'CSTR_Feature_Datasets.mat'));

%% 2. CONFIGURE EXPERIMENT

samplingInterval = 600;  % 10 minutes in seconds

delayMinutes = [0 10 20 40 60];

delaySeconds = delayMinutes * 60;

% Exclude the final hour of the simulation so that
% delayed labels can arrive within the simulation window.
sampleTimes = (600:600:21000)';

nSamples = numel(sampleTimes);

fprintf('\nSampling interval: %d minutes\n', ...
    samplingInterval/60);

fprintf('Number of sampling points: %d\n', nSamples);

fprintf('Reporting delays: ');
fprintf('%d ', delayMinutes);
fprintf('minutes\n');

%% 3. CONVERT FEATURE DATA TO NUMERIC MATRICES

X_baseline_all = features.X_baseline;

X_drift_all = features.X_drift;

if istable(X_baseline_all) || istimetable(X_baseline_all)
    X_baseline_all = table2array(X_baseline_all);
end

if istable(X_drift_all) || istimetable(X_drift_all)
    X_drift_all = table2array(X_drift_all);
end

X_baseline_all = double(X_baseline_all);
X_drift_all = double(X_drift_all);

timeBaseline = double(features.time_baseline(:));
timeDrift = double(features.time_drift(:));

yBaseline = double(features.y_baseline(:));
yDrift = double(features.y_drift(:));

%% 4. SELECT BASELINE TRAINING SAMPLES

baselineRows = zeros(nSamples,1);

baselineLabels = zeros(nSamples,1);

for i = 1:nSamples

    [timeDifference,idx] = ...
        min(abs(timeBaseline-sampleTimes(i)));

    assert(timeDifference <= 0.5, ...
        'Baseline sample timestamp not found.');

    baselineRows(i) = idx;

    baselineLabels(i) = yBaseline(idx);

end

% Use measured temperature and feed concentration only.
X_train = X_baseline_all(baselineRows,1:2);

y_train = baselineLabels;

fprintf('\nBaseline training samples: %d\n', ...
    size(X_train,1));

%% 5. SELECT DRIFT EVALUATION SAMPLES

driftRows = zeros(nSamples,1);

actual = zeros(nSamples,1);

for i = 1:nSamples

    [timeDifference,idx] = ...
        min(abs(timeDrift-sampleTimes(i)));

    assert(timeDifference <= 0.5, ...
        'Drift sample timestamp not found.');

    driftRows(i) = idx;

    actual(i) = yDrift(idx);

end

X_test = X_drift_all(driftRows,1:2);

fprintf('Drift evaluation samples: %d\n', ...
    size(X_test,1));

%% 6. TRAIN STATIC GPR MODEL

staticModel = fitrgp( ...
    X_train, y_train, ...
    'KernelFunction','squaredexponential', ...
    'BasisFunction','constant', ...
    'FitMethod','exact', ...
    'PredictMethod','exact', ...
    'Standardize',true);

staticPred = predict(staticModel,X_test);

staticPred = staticPred(:);

fprintf('\nStatic GPR training completed.\n');

%% 7. INITIALIZE RESULT STORAGE

results = struct();

summaryRows = cell(numel(delayMinutes),9);

%% 8. RUN REPORTING DELAY EXPERIMENTS

for d = 1:numel(delayMinutes)

    currentDelay = delaySeconds(d);

    fprintf('\n--------------------------------------------\n');
    fprintf('REPORTING DELAY: %d MINUTES\n', ...
        delayMinutes(d));
    fprintf('--------------------------------------------\n');

    %% Initialize adaptive training dataset

    X_adaptive = X_train;

    y_adaptive = y_train;

    arrivalTimes = sampleTimes + currentDelay;

    processed = false(nSamples,1);

    adaptivePred = zeros(nSamples,1);

    availableLabels = zeros(nSamples,1);

    updateCount = 0;

    %% Prequential prediction loop

    for j = 1:nSamples

        currentTime = sampleTimes(j);

        % STEP A:
        % Incorporate labels that arrived strictly before
        % the current prediction timestamp.

        arrivedBefore = find( ...
            arrivalTimes < currentTime & ~processed);

        for m = 1:numel(arrivedBefore)

            idx = arrivedBefore(m);

            historicalRow = driftRows(idx);

            X_new = X_drift_all(historicalRow,1:2);

            y_new = actual(idx);

            X_adaptive = [X_adaptive; X_new];

            y_adaptive = [y_adaptive; y_new];

            processed(idx) = true;

            updateCount = updateCount + 1;

        end

        % STEP B:
        % Train using currently available labels.

        adaptiveModel = fitrgp( ...
            X_adaptive, y_adaptive, ...
            'KernelFunction','squaredexponential', ...
            'BasisFunction','constant', ...
            'FitMethod','exact', ...
            'PredictMethod','exact', ...
            'Standardize',true);

        % STEP C:
        % Predict before incorporating labels arriving
        % at exactly the current timestamp.

        [prediction,~] = predict( ...
            adaptiveModel,X_test(j,:));

        adaptivePred(j) = prediction;

        availableLabels(j) = size(X_adaptive,1);

        % STEP D:
        % Incorporate labels arriving at this timestamp
        % after generating the current prediction.

        arrivedNow = find( ...
            arrivalTimes == currentTime & ~processed);

        for m = 1:numel(arrivedNow)

            idx = arrivedNow(m);

            historicalRow = driftRows(idx);

            X_new = X_drift_all(historicalRow,1:2);

            y_new = actual(idx);

            X_adaptive = [X_adaptive; X_new];

            y_adaptive = [y_adaptive; y_new];

            processed(idx) = true;

            updateCount = updateCount + 1;

        end

    end

    %% 9. CALCULATE PERFORMANCE METRICS

    staticRMSE = sqrt(mean((actual-staticPred).^2));

    adaptiveRMSE = sqrt(mean((actual-adaptivePred).^2));

    staticMAE = mean(abs(actual-staticPred));

    adaptiveMAE = mean(abs(actual-adaptivePred));

    SST = sum((actual-mean(actual)).^2);

    staticR2 = 1 - ...
        sum((actual-staticPred).^2)/SST;

    adaptiveR2 = 1 - ...
        sum((actual-adaptivePred).^2)/SST;

    rmseImprovement = ...
        (staticRMSE-adaptiveRMSE)/staticRMSE*100;

    maeImprovement = ...
        (staticMAE-adaptiveMAE)/staticMAE*100;

    %% 10. STORE EXPERIMENT RESULTS

    fieldName = sprintf('Delay_%dmin',delayMinutes(d));

    results.(fieldName).delay_minutes = delayMinutes(d);

    results.(fieldName).sample_times = sampleTimes;

    results.(fieldName).actual = actual;

    results.(fieldName).static_prediction = staticPred;

    results.(fieldName).adaptive_prediction = adaptivePred;

    results.(fieldName).available_labels = availableLabels;

    results.(fieldName).static_RMSE = staticRMSE;

    results.(fieldName).adaptive_RMSE = adaptiveRMSE;

    results.(fieldName).static_MAE = staticMAE;

    results.(fieldName).adaptive_MAE = adaptiveMAE;

    results.(fieldName).static_R2 = staticR2;

    results.(fieldName).adaptive_R2 = adaptiveR2;

    results.(fieldName).RMSE_improvement = rmseImprovement;

    results.(fieldName).MAE_improvement = maeImprovement;

    results.(fieldName).updates = updateCount;

    results.(fieldName).final_training_samples = ...
        size(X_adaptive,1);

    %% 11. DISPLAY RESULTS

    fprintf('\nStatic GPR:\n');

    fprintf('RMSE: %.5f\n',staticRMSE);

    fprintf('MAE : %.5f\n',staticMAE);

    fprintf('R2  : %.5f\n',staticR2);

    fprintf('\nAdaptive GPR:\n');

    fprintf('RMSE: %.5f\n',adaptiveRMSE);

    fprintf('MAE : %.5f\n',adaptiveMAE);

    fprintf('R2  : %.5f\n',adaptiveR2);

    fprintf('\nRMSE improvement: %.2f%%\n', ...
        rmseImprovement);

    fprintf('MAE improvement: %.2f%%\n', ...
        maeImprovement);

    fprintf('Adaptive updates: %d\n',updateCount);

    fprintf('Final training samples: %d\n', ...
        size(X_adaptive,1));

    %% 12. ADD SUMMARY ROW

    summaryRows(d,:) = {
        delayMinutes(d), ...
        staticRMSE, ...
        adaptiveRMSE, ...
        staticMAE, ...
        adaptiveMAE, ...
        staticR2, ...
        adaptiveR2, ...
        rmseImprovement, ...
        maeImprovement
    };

end

%% 13. CREATE FINAL COMPARISON TABLE

summaryTable = cell2table(summaryRows, ...
    'VariableNames', {
        'Delay_Minutes', ...
        'Static_RMSE', ...
        'Adaptive_RMSE', ...
        'Static_MAE', ...
        'Adaptive_MAE', ...
        'Static_R2', ...
        'Adaptive_R2', ...
        'RMSE_Improvement_Percent', ...
        'MAE_Improvement_Percent'
    });

fprintf('\n============================================\n');

fprintf('FINAL DELAY SENSITIVITY COMPARISON\n');

fprintf('============================================\n');

disp(summaryTable);

%% 14. SAVE RESULTS

outputFile = fullfile(dataPath, ...
    'CSTR_Delay_Sensitivity_Results_v2.mat');

save(outputFile, ...
    'results', ...
    'summaryTable', ...
    'delayMinutes', ...
    'sampleTimes', ...
    '-v7.3');

metricsFolder = ...
    'D:\Projects\softsensor\results\metrics';

if ~exist(metricsFolder,'dir')
    mkdir(metricsFolder);
end

writetable(summaryTable, ...
    fullfile(metricsFolder, ...
    'Delay_Sensitivity_Comparison_v2.csv'));

fprintf('\nMAT file saved:\n%s\n',outputFile);

fprintf('\nCSV file saved successfully.\n');

fprintf('\n============================================\n');

fprintf('IMPROVED DELAY SENSITIVITY COMPLETED\n');

fprintf('============================================\n');