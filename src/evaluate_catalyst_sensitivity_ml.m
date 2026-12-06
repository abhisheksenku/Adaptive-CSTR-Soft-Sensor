%% CATALYST DEGRADATION SENSITIVITY - ML EVALUATION
% Static GPR vs Adaptive GPR
%
% Scenarios:
% D1: 10% catalyst degradation
% D2: 20% catalyst degradation
% D3: 30% catalyst degradation
% D4: 40% catalyst degradation
%
% Sampling interval: 10 minutes
% Laboratory reporting delay: 20 minutes
% Baseline training samples: 35
% Drift evaluation samples: 35
%
% Features:
% 1. Measured reactor temperature
% 2. Measured feed concentration
%
% Target:
% True reactor concentration

clear;
clc;

fprintf('\n============================================\n');
fprintf('CATALYST SENSITIVITY - ML EVALUATION\n');
fprintf('============================================\n');

%% 1. PATH CONFIGURATION

dataPath = 'D:\Projects\softsensor\data';

metricsFolder = ...
    'D:\Projects\softsensor\results\metrics';

if ~exist(metricsFolder,'dir')
    mkdir(metricsFolder);
end

%% 2. EXPERIMENT CONFIGURATION

scenarioNames = {
    'D1_Mild'
    'D2_Moderate'
    'D3_Severe'
    'D4_Existing'
};

degradationPercentages = [10 20 30 40];

samplingInterval = 600;

reportingDelay = 1200;

sampleTimes = (600:600:21000)';

nSamples = numel(sampleTimes);

fprintf('\nSampling interval: %d minutes\n', ...
    samplingInterval/60);

fprintf('Reporting delay: %d minutes\n', ...
    reportingDelay/60);

fprintf('Evaluation samples per scenario: %d\n', ...
    nSamples);

%% 3. LOAD BASELINE FEATURE DATA

baselineFile = fullfile(dataPath, ...
    'CSTR_Feature_Datasets.mat');

assert(exist(baselineFile,'file') == 2, ...
    'Baseline feature dataset not found.');

loadedData = load(baselineFile);

features = loadedData.features;

X_baseline_all = features.X_baseline;

if istable(X_baseline_all) || ...
        istimetable(X_baseline_all)

    X_baseline_all = table2array(X_baseline_all);

end

X_baseline_all = double(X_baseline_all);

timeBaseline = double(features.time_baseline(:));

yBaseline = double(features.y_baseline(:));

%% 4. SELECT BASELINE TRAINING SAMPLES

baselineRows = zeros(nSamples,1);

for i = 1:nSamples

    [timeDifference,idx] = ...
        min(abs(timeBaseline-sampleTimes(i)));

    assert(timeDifference <= 0.5, ...
        'Baseline timestamp not found: %.2f', ...
        sampleTimes(i));

    baselineRows(i) = idx;

end

% Use only measured temperature and feed concentration.

X_train = X_baseline_all(baselineRows,1:2);

y_train = yBaseline(baselineRows);

fprintf('\nBaseline training samples: %d\n', ...
    size(X_train,1));

%% 5. TRAIN STATIC GPR MODEL

fprintf('\nTraining static GPR model...\n');

staticModel = fitrgp( ...
    X_train, ...
    y_train, ...
    'KernelFunction','squaredexponential', ...
    'BasisFunction','constant', ...
    'FitMethod','exact', ...
    'PredictMethod','exact', ...
    'Standardize',true);

fprintf('Static GPR training completed.\n');

%% 6. INITIALIZE RESULT STORAGE

results = struct();

summaryRows = cell(numel(scenarioNames),13);

%% 7. EVALUATE EACH DEGRADATION SCENARIO

for s = 1:numel(scenarioNames)

    scenario = scenarioNames{s};

    degradation = degradationPercentages(s);

    fprintf('\n============================================\n');
    fprintf('SCENARIO: %s\n',scenario);
    fprintf('CATALYST DEGRADATION: %d%%\n',degradation);
    fprintf('============================================\n');

    %% 7.1 LOAD SCENARIO DATA

    scenarioFile = fullfile(dataPath, ...
        ['CSTR_Catalyst_' scenario '.mat']);

    assert(exist(scenarioFile,'file') == 2, ...
        'Scenario dataset not found: %s',scenarioFile);

    loadedScenario = load(scenarioFile,'drift');

    drift = loadedScenario.drift;

    timeDrift = double(drift.time(:));

    %% 7.2 EXTRACT MEASURED FEATURES AND TARGET

    measuredT = double(drift.measured_T(:));

    measuredCAf = double(drift.measured_CAf(:));

    trueCA = double(drift.true_CA(:));

    assert(numel(timeDrift) == numel(measuredT), ...
        'Temperature/time dimension mismatch.');

    assert(numel(timeDrift) == numel(measuredCAf), ...
        'Feed concentration/time dimension mismatch.');

    assert(numel(timeDrift) == numel(trueCA), ...
        'Target/time dimension mismatch.');

    %% 7.3 SELECT DRIFT EVALUATION SAMPLES

    driftRows = zeros(nSamples,1);

    actual = zeros(nSamples,1);

    X_test = zeros(nSamples,2);

    for i = 1:nSamples

        [timeDifference,idx] = ...
            min(abs(timeDrift-sampleTimes(i)));

        assert(timeDifference <= 0.5, ...
            'Drift timestamp not found: %.2f', ...
            sampleTimes(i));

        driftRows(i) = idx;

        X_test(i,1) = measuredT(idx);

        X_test(i,2) = measuredCAf(idx);

        actual(i) = trueCA(idx);

    end

    fprintf('Evaluation samples: %d\n', ...
        size(X_test,1));

    %% 7.4 STATIC GPR PREDICTION

    staticPred = predict(staticModel,X_test);

    staticPred = staticPred(:);

    %% 7.5 INITIALIZE ADAPTIVE GPR

    X_adaptive = X_train;

    y_adaptive = y_train;

    arrivalTimes = sampleTimes + reportingDelay;

    processed = false(nSamples,1);

    adaptivePred = zeros(nSamples,1);

    availableLabels = zeros(nSamples,1);

    updateCount = 0;

    %% 7.6 PREQUENTIAL ADAPTIVE LEARNING

    fprintf('\nRunning delayed-label adaptive learning...\n');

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

            % Use the original historical feature values.
            X_new = X_test(idx,:);

            y_new = actual(idx);

            X_adaptive = [X_adaptive; X_new];

            y_adaptive = [y_adaptive; y_new];

            processed(idx) = true;

            updateCount = updateCount + 1;

        end

        % STEP B:
        % Train using currently available labels.

        adaptiveModel = fitrgp( ...
            X_adaptive, ...
            y_adaptive, ...
            'KernelFunction','squaredexponential', ...
            'BasisFunction','constant', ...
            'FitMethod','exact', ...
            'PredictMethod','exact', ...
            'Standardize',true);

        % STEP C:
        % Predict current sample before incorporating labels
        % arriving exactly at the current timestamp.

        prediction = predict( ...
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

            X_new = X_test(idx,:);

            y_new = actual(idx);

            X_adaptive = [X_adaptive; X_new];

            y_adaptive = [y_adaptive; y_new];

            processed(idx) = true;

            updateCount = updateCount + 1;

        end

    end

    %% 7.7 CALCULATE PERFORMANCE METRICS

    SST = sum((actual-mean(actual)).^2);

    assert(SST > 0, ...
        'R2 cannot be calculated because target variance is zero.');

    staticRMSE = sqrt(mean((actual-staticPred).^2));

    adaptiveRMSE = sqrt(mean((actual-adaptivePred).^2));

    staticMAE = mean(abs(actual-staticPred));

    adaptiveMAE = mean(abs(actual-adaptivePred));

    staticR2 = 1 - ...
        sum((actual-staticPred).^2)/SST;

    adaptiveR2 = 1 - ...
        sum((actual-adaptivePred).^2)/SST;

    rmseImprovement = ...
        (staticRMSE-adaptiveRMSE)/staticRMSE*100;

    maeImprovement = ...
        (staticMAE-adaptiveMAE)/staticMAE*100;

    %% 7.8 STORE RESULTS

    fieldName = scenario;

    results.(fieldName).scenario = scenario;

    results.(fieldName).degradation_percent = degradation;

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

    results.(fieldName).final_adaptive_model = adaptiveModel;

    %% 7.9 DISPLAY SCENARIO RESULTS

    fprintf('\nSTATIC GPR\n');

    fprintf('RMSE: %.5f\n',staticRMSE);

    fprintf('MAE:  %.5f\n',staticMAE);

    fprintf('R2:   %.5f\n',staticR2);

    fprintf('\nADAPTIVE GPR\n');

    fprintf('RMSE: %.5f\n',adaptiveRMSE);

    fprintf('MAE:  %.5f\n',adaptiveMAE);

    fprintf('R2:   %.5f\n',adaptiveR2);

    fprintf('\nRMSE improvement: %.2f%%\n', ...
        rmseImprovement);

    fprintf('MAE improvement: %.2f%%\n', ...
        maeImprovement);

    fprintf('Delayed-label updates: %d\n',updateCount);

    fprintf('Final training samples: %d\n', ...
        size(X_adaptive,1));

    %% 7.10 SUMMARY ROW

    summaryRows(s,:) = { ...
        scenario, ...
        degradation, ...
        staticRMSE, ...
        adaptiveRMSE, ...
        staticMAE, ...
        adaptiveMAE, ...
        staticR2, ...
        adaptiveR2, ...
        rmseImprovement, ...
        maeImprovement, ...
        updateCount, ...
        size(X_adaptive,1), ...
        nSamples};

end

%% 8. CREATE FINAL COMPARISON TABLE

summaryTable = cell2table(summaryRows, ...
    'VariableNames',{ ...
        'Scenario', ...
        'Degradation_Percent', ...
        'Static_RMSE', ...
        'Adaptive_RMSE', ...
        'Static_MAE', ...
        'Adaptive_MAE', ...
        'Static_R2', ...
        'Adaptive_R2', ...
        'RMSE_Improvement_Percent', ...
        'MAE_Improvement_Percent', ...
        'Delayed_Label_Updates', ...
        'Final_Training_Samples', ...
        'Evaluation_Samples'});

fprintf('\n============================================\n');

fprintf('FINAL CATALYST SENSITIVITY ML COMPARISON\n');

fprintf('============================================\n');

disp(summaryTable);

%% 9. SAVE RESULTS

outputFile = fullfile(dataPath, ...
    'CSTR_Catalyst_Sensitivity_ML_Results.mat');

save(outputFile, ...
    'results', ...
    'summaryTable', ...
    'scenarioNames', ...
    'degradationPercentages', ...
    'sampleTimes', ...
    'samplingInterval', ...
    'reportingDelay', ...
    '-v7.3');

%% 10. EXPORT CSV

csvFile = fullfile(metricsFolder, ...
    'Catalyst_Sensitivity_ML_Comparison.csv');

writetable(summaryTable,csvFile);

%% 11. COMPLETION

fprintf('\n============================================\n');

fprintf('CATALYST SENSITIVITY ML EVALUATION COMPLETED\n');

fprintf('============================================\n');

fprintf('\nMAT file:\n%s\n',outputFile);

fprintf('\nCSV file:\n%s\n',csvFile);

fprintf('\n============================================\n');