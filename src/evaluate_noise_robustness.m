%% SENSOR NOISE ROBUSTNESS - ML EVALUATION
clear;
clc;

fprintf('\n============================================\n');
fprintf('ML SENSOR NOISE ROBUSTNESS EVALUATION\n');
fprintf('============================================\n');

%% 1. LOAD EXISTING DATA

dataPath = 'D:\Projects\softsensor\data';

load(fullfile(dataPath, 'CSTR_Noise_Robustness.mat'));
load(fullfile(dataPath, 'CSTR_Feature_Datasets.mat'));
load(fullfile(dataPath, 'CSTR_Delayed_Laboratory_Labels.mat'));

%% 2. BASELINE TRAINING DATA

% Use only measured temperature and feed concentration.
X_train = features.X_baseline( ...
    lab.baseline.FeatureRow, 1:2);

% Convert table or timetable to numeric matrix.
if istable(X_train) || istimetable(X_train)
    X_train = table2array(X_train);
end

X_train = double(X_train);

y_train = double(lab.baseline.Lab_CA);
y_train = y_train(:);

assert(size(X_train,1) == numel(y_train), ...
    'Baseline training dimensions do not match.');

assert(size(X_train,2) == 2, ...
    'Expected exactly two input features.');

fprintf('\nBaseline training samples: %d\n', ...
    size(X_train,1));

%% 3. TRAIN STATIC GPR

staticModel = fitrgp(X_train, y_train, ...
    'KernelFunction', 'squaredexponential', ...
    'BasisFunction', 'constant', ...
    'FitMethod', 'exact', ...
    'PredictMethod', 'exact', ...
    'Standardize', true);

fprintf('Static GPR training completed.\n');

%% 4. EXPERIMENT CONFIGURATION

reportingDelay = 1200;

sampleTimes = (1800:1800:19800)';

conditions = {'Low', 'Normal', 'High'};

results = struct();

summaryRows = cell(numel(conditions), 9);

%% 5. EVALUATE EACH NOISE CONDITION

for k = 1:numel(conditions)

    condition = conditions{k};

    fprintf('\n--------------------------------------------\n');
    fprintf('Evaluating %s Noise\n', condition);
    fprintf('--------------------------------------------\n');

    %% 5.1 EXTRACT SIMULATION DATA

    D = robustness.(condition);

    time = double(D.time(:));
    trueCA = double(D.true_CA(:));

    measuredFeatures = [
        double(D.measured_T(:)), ...
        double(D.measured_CAf(:))
    ];

    assert(size(measuredFeatures,1) == numel(time), ...
        'Feature and time dimensions do not match.');

    %% 5.2 LOCATE LABORATORY SAMPLING POINTS

    nSamples = numel(sampleTimes);

    featureRows = zeros(nSamples,1);
    actualTimes = zeros(nSamples,1);
    labLabels = zeros(nSamples,1);

    for j = 1:nSamples

        [timeDifference, idx] = ...
            min(abs(time - sampleTimes(j)));

        assert(timeDifference <= 0.5, ...
            'Laboratory sampling timestamp not found.');

        featureRows(j) = idx;
        actualTimes(j) = time(idx);
        labLabels(j) = trueCA(idx);

    end

    %% 5.3 GENERATE DELAYED LABEL ARRIVAL TIMES

    arrivalTimes = actualTimes + reportingDelay;

    %% 5.4 STATIC GPR PREDICTIONS

    X_test = measuredFeatures(featureRows,:);

    [staticPred, staticStd] = predict( ...
        staticModel, X_test);

    staticPred = staticPred(:);
    staticStd = staticStd(:);

    %% 5.5 ADAPTIVE GPR

    X_adaptive = X_train;
    y_adaptive = y_train;

    adaptivePred = zeros(nSamples,1);
    adaptiveStd = zeros(nSamples,1);

    availableLabels = zeros(nSamples,1);

    updateCount = 0;

    for j = 1:nSamples

        currentTime = actualTimes(j);

        % Identify labels that have arrived before this prediction.
        arrived = find(arrivalTimes <= currentTime);

        for m = 1:numel(arrived)

            labelIndex = arrived(m);

            % Recover historical measured features.
            historicalRow = featureRows(labelIndex);

            X_new = measuredFeatures(historicalRow,:);
            y_new = labLabels(labelIndex);

            % Both inputs are numeric arrays.
            X_new = double(X_new);
            y_new = double(y_new);

            % Append historical feature and delayed label.
            X_adaptive = [X_adaptive; X_new];
            y_adaptive = [y_adaptive; y_new];

            % Prevent processing the same label twice.
            arrivalTimes(labelIndex) = Inf;

            updateCount = updateCount + 1;

        end

        % Train using currently available laboratory labels.
        adaptiveModel = fitrgp( ...
            X_adaptive, y_adaptive, ...
            'KernelFunction', 'squaredexponential', ...
            'BasisFunction', 'constant', ...
            'FitMethod', 'exact', ...
            'PredictMethod', 'exact', ...
            'Standardize', true);

        % Predict before the current laboratory label arrives.
        X_current = measuredFeatures(featureRows(j),:);

        [prediction, predictionStd] = predict( ...
            adaptiveModel, X_current);

        adaptivePred(j) = prediction;
        adaptiveStd(j) = predictionStd;

        availableLabels(j) = size(X_adaptive,1);

    end

    %% 5.6 PERFORMANCE METRICS

    actual = labLabels;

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

    %% 5.7 STORE RESULTS

    results.(condition).time = actualTimes;

    results.(condition).actual = actual;

    results.(condition).static_prediction = staticPred;

    results.(condition).adaptive_prediction = adaptivePred;

    results.(condition).static_std = staticStd;

    results.(condition).adaptive_std = adaptiveStd;

    results.(condition).available_labels = availableLabels;

    results.(condition).static_RMSE = staticRMSE;

    results.(condition).adaptive_RMSE = adaptiveRMSE;

    results.(condition).static_MAE = staticMAE;

    results.(condition).adaptive_MAE = adaptiveMAE;

    results.(condition).static_R2 = staticR2;

    results.(condition).adaptive_R2 = adaptiveR2;

    results.(condition).RMSE_improvement = rmseImprovement;

    results.(condition).MAE_improvement = maeImprovement;

    results.(condition).updates = updateCount;

    results.(condition).final_training_samples = ...
        size(X_adaptive,1);

    %% 5.8 DISPLAY RESULTS

    fprintf('\nStatic GPR:\n');

    fprintf('RMSE: %.4f\n', staticRMSE);
    fprintf('MAE : %.4f\n', staticMAE);
    fprintf('R2  : %.4f\n', staticR2);

    fprintf('\nAdaptive GPR:\n');

    fprintf('RMSE: %.4f\n', adaptiveRMSE);
    fprintf('MAE : %.4f\n', adaptiveMAE);
    fprintf('R2  : %.4f\n', adaptiveR2);

    fprintf('\nRMSE improvement: %.2f%%\n', ...
        rmseImprovement);

    fprintf('MAE improvement: %.2f%%\n', ...
        maeImprovement);

    fprintf('Adaptive updates: %d\n', updateCount);

    fprintf('Final training samples: %d\n', ...
        size(X_adaptive,1));

    %% 5.9 SUMMARY ROW

    summaryRows(k,:) = {
        condition, ...
        staticRMSE, adaptiveRMSE, ...
        staticMAE, adaptiveMAE, ...
        staticR2, adaptiveR2, ...
        rmseImprovement, maeImprovement
    };

end

%% 6. CREATE COMPARISON TABLE

summaryTable = cell2table(summaryRows, ...
    'VariableNames', {
        'NoiseCondition', ...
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
fprintf('FINAL NOISE ROBUSTNESS COMPARISON\n');
fprintf('============================================\n');

disp(summaryTable);

%% 7. SAVE RESULTS

outputFile = fullfile(dataPath, ...
    'CSTR_Noise_Robustness_ML_Results.mat');

save(outputFile, ...
    'results', ...
    'summaryTable', ...
    'staticModel', ...
    'sampleTimes', ...
    '-v7.3');

metricsFolder = ...
    'D:\Projects\softsensor\results\metrics';

if ~exist(metricsFolder,'dir')
    mkdir(metricsFolder);
end

writetable(summaryTable, ...
    fullfile(metricsFolder, ...
    'Noise_Robustness_Comparison.csv'));

fprintf('\nResults saved to:\n%s\n', outputFile);

fprintf('\nCSV saved successfully.\n');

fprintf('\n============================================\n');
fprintf('NOISE ROBUSTNESS ML EVALUATION COMPLETED\n');
fprintf('============================================\n');