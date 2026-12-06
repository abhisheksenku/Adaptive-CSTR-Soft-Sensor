%% LABORATORY REPORTING DELAY SENSITIVITY
clear;
clc;

fprintf('\n============================================\n');
fprintf('LABORATORY DELAY SENSITIVITY EVALUATION\n');
fprintf('============================================\n');

%% 1. LOAD DATA

dataPath = 'D:\Projects\softsensor\data';

load(fullfile(dataPath, 'CSTR_Feature_Datasets.mat'));
load(fullfile(dataPath, 'CSTR_Delayed_Laboratory_Labels.mat'));

%% 2. PREPARE BASELINE TRAINING DATA

X_train = features.X_baseline( ...
    lab.baseline.FeatureRow, 1:2);

if istable(X_train) || istimetable(X_train)
    X_train = table2array(X_train);
end

X_train = double(X_train);

y_train = double(lab.baseline.Lab_CA(:));

%% 3. PREPARE DRIFT TEST DATA

X_drift = features.X_drift(:,1:2);

if istable(X_drift) || istimetable(X_drift)
    X_drift = table2array(X_drift);
end

X_drift = double(X_drift);

testRows = double(lab.drift.FeatureRow(:));

X_test = X_drift(testRows,:);

actual = double(lab.drift.Lab_CA(:));

sampleTimes = double(lab.drift.SampleTime(:));

nSamples = numel(sampleTimes);

assert(size(X_test,1) == nSamples, ...
    'Drift feature and laboratory label dimensions mismatch.');

fprintf('\nBaseline training samples: %d\n', ...
    size(X_train,1));

fprintf('Drift evaluation samples: %d\n', nSamples);

%% 4. TRAIN STATIC GPR

staticModel = fitrgp(X_train, y_train, ...
    'KernelFunction','squaredexponential', ...
    'BasisFunction','constant', ...
    'FitMethod','exact', ...
    'PredictMethod','exact', ...
    'Standardize',true);

staticPred = predict(staticModel,X_test);
staticPred = staticPred(:);

%% 5. DEFINE LABORATORY DELAYS

delayMinutes = [0 10 20 40];

delaySeconds = delayMinutes * 60;

results = struct();

summaryRows = cell(numel(delayMinutes),8);

%% 6. EVALUATE EACH REPORTING DELAY

for d = 1:numel(delayMinutes)

    delay = delaySeconds(d);

    fprintf('\n--------------------------------------------\n');
    fprintf('Laboratory delay: %d minutes\n', ...
        delayMinutes(d));
    fprintf('--------------------------------------------\n');

    %% Initialize adaptive training data

    X_adaptive = X_train;
    y_adaptive = y_train;

    arrivalTimes = sampleTimes + delay;

    processed = false(nSamples,1);

    adaptivePred = zeros(nSamples,1);

    availableLabels = zeros(nSamples,1);

    updateCount = 0;

    %% Prequential adaptive evaluation

    for j = 1:nSamples

        currentTime = sampleTimes(j);

        % Process labels that arrived strictly before
        % the current prediction timestamp.

        arrived = find( ...
            arrivalTimes < currentTime & ~processed);

        for m = 1:numel(arrived)

            idx = arrived(m);

            historicalRow = testRows(idx);

            X_new = X_drift(historicalRow,:);
            y_new = actual(idx);

            X_adaptive = [X_adaptive; X_new];
            y_adaptive = [y_adaptive; y_new];

            processed(idx) = true;

            updateCount = updateCount + 1;

        end

        % Retrain using currently available labels.

        adaptiveModel = fitrgp( ...
            X_adaptive, y_adaptive, ...
            'KernelFunction','squaredexponential', ...
            'BasisFunction','constant', ...
            'FitMethod','exact', ...
            'PredictMethod','exact', ...
            'Standardize',true);

        % Generate prediction before any label arriving
        % at this exact timestamp is incorporated.

        [prediction,~] = predict( ...
            adaptiveModel, X_test(j,:));

        adaptivePred(j) = prediction;

        availableLabels(j) = size(X_adaptive,1);

        % After prediction, process labels arriving at
        % the current timestamp. They become available
        % for subsequent predictions.

        arrivedNow = find( ...
            arrivalTimes == currentTime & ~processed);

        for m = 1:numel(arrivedNow)

            idx = arrivedNow(m);

            historicalRow = testRows(idx);

            X_new = X_drift(historicalRow,:);
            y_new = actual(idx);

            X_adaptive = [X_adaptive; X_new];
            y_adaptive = [y_adaptive; y_new];

            processed(idx) = true;

            updateCount = updateCount + 1;

        end

    end

    %% Calculate performance metrics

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

    %% Store results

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

    %% Display results

    fprintf('\nStatic GPR:\n');
    fprintf('RMSE: %.4f\n',staticRMSE);
    fprintf('MAE : %.4f\n',staticMAE);
    fprintf('R2  : %.4f\n',staticR2);

    fprintf('\nAdaptive GPR:\n');
    fprintf('RMSE: %.4f\n',adaptiveRMSE);
    fprintf('MAE : %.4f\n',adaptiveMAE);
    fprintf('R2  : %.4f\n',adaptiveR2);

    fprintf('\nRMSE improvement: %.2f%%\n', ...
        rmseImprovement);

    fprintf('MAE improvement: %.2f%%\n', ...
        maeImprovement);

    fprintf('Adaptive updates: %d\n',updateCount);

    fprintf('Final training samples: %d\n', ...
        size(X_adaptive,1));

    %% Add comparison row

    summaryRows(d,:) = {
        delayMinutes(d), ...
        staticRMSE, ...
        adaptiveRMSE, ...
        staticMAE, ...
        adaptiveMAE, ...
        staticR2, ...
        adaptiveR2, ...
        rmseImprovement
    };

end

%% 7. CREATE SUMMARY TABLE

summaryTable = cell2table(summaryRows, ...
    'VariableNames', {
        'Delay_Minutes', ...
        'Static_RMSE', ...
        'Adaptive_RMSE', ...
        'Static_MAE', ...
        'Adaptive_MAE', ...
        'Static_R2', ...
        'Adaptive_R2', ...
        'RMSE_Improvement_Percent'
    });

fprintf('\n============================================\n');
fprintf('FINAL LABORATORY DELAY COMPARISON\n');
fprintf('============================================\n');

disp(summaryTable);

%% 8. SAVE RESULTS

outputFile = fullfile(dataPath, ...
    'CSTR_Delay_Sensitivity_Results.mat');

save(outputFile, ...
    'results', ...
    'summaryTable', ...
    'delayMinutes', ...
    'staticModel', ...
    '-v7.3');

metricsFolder = ...
    'D:\Projects\softsensor\results\metrics';

if ~exist(metricsFolder,'dir')
    mkdir(metricsFolder);
end

writetable(summaryTable, ...
    fullfile(metricsFolder, ...
    'Delay_Sensitivity_Comparison.csv'));

fprintf('\nResults saved to:\n%s\n',outputFile);

fprintf('\nCSV saved successfully.\n');

fprintf('\n============================================\n');
fprintf('DELAY SENSITIVITY EVALUATION COMPLETED\n');
fprintf('============================================\n');