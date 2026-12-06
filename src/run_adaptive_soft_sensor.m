%% DELAYED-LABEL ADAPTIVE GPR SOFT SENSOR
% Static model: baseline-only training.
% Adaptive model: updates using drift laboratory labels when they arrive.
% Every prediction is generated before its own label becomes available.

clc;

%% 1. Load datasets and static model
dataFolder = 'D:\Projects\softsensor\data';

F = load(fullfile(dataFolder, ...
    'CSTR_Feature_Datasets.mat'), 'features');

L = load(fullfile(dataFolder, ...
    'CSTR_Delayed_Laboratory_Labels.mat'), 'lab');

S = load(fullfile(dataFolder, ...
    'CSTR_Static_GPR_Results.mat'), 'staticModel', 'results');

features = F.features;
lab = L.lab;
staticModel = S.staticModel;
staticResults = S.results;

%% 2. Configure adaptive experiment
inputNames = {'Measured_T', 'Measured_CAf'};

X_train = features.X_baseline( ...
    lab.baseline.FeatureRow, inputNames);

y_train = lab.baseline.Lab_CA;

X_drift = features.X_drift;
y_drift = lab.drift.Lab_CA;

events = lab.drift;

nEvents = height(events);

adaptivePredictions = zeros(nEvents, 1);
adaptiveStd = zeros(nEvents, 1);
trainingCount = zeros(nEvents, 1);
updatesBeforePrediction = zeros(nEvents, 1);

%% 3. Initialize event processing
nextArrival = 1;
updateCount = 0;

fprintf('\n========================================\n');
fprintf('DELAYED-LABEL ADAPTIVE GPR EXPERIMENT\n');
fprintf('========================================\n');

fprintf('Initial baseline training samples: %d\n', ...
    numel(y_train));

fprintf('Drift laboratory events: %d\n', nEvents);

%% 4. Sequential prediction and delayed updates
for i = 1:nEvents

    currentTime = events.SampleTime(i);

    % Process only labels that have arrived by current time.
    while nextArrival <= nEvents && ...
          events.ArrivalTime(nextArrival) <= currentTime

        historicalRow = events.FeatureRow(nextArrival);

        X_new = X_drift(historicalRow, inputNames);
        y_new = events.Lab_CA(nextArrival);

        % Add the historical sampling-time record.
        X_train = [X_train; X_new];
        y_train = [y_train; y_new];

        updateCount = updateCount + 1;
        nextArrival = nextArrival + 1;
    end

    % Train/update the model using currently available labels.
    adaptiveModel = fitrgp( ...
        X_train, ...
        y_train, ...
        'KernelFunction', 'squaredexponential', ...
        'BasisFunction', 'constant', ...
        'FitMethod', 'exact', ...
        'PredictMethod', 'exact', ...
        'Standardize', true);

    % Predict at the original sampling time.
    predictionRow = X_drift( ...
        events.FeatureRow(i), inputNames);

    [prediction, uncertainty] = ...
        predict(adaptiveModel, predictionRow);

    adaptivePredictions(i) = prediction;
    adaptiveStd(i) = uncertainty;
    trainingCount(i) = numel(y_train);
    updatesBeforePrediction(i) = updateCount;

    fprintf(['Sample %2d | Time: %5.0f s | ' ...
             'Available labels: %2d | Prediction: %.4f\n'], ...
        i, currentTime, updateCount, prediction);
end

%% 5. Process remaining labels after the final prediction
% The final laboratory result arrives after the final sample time.
% It updates the final model but cannot affect earlier predictions.

while nextArrival <= nEvents

    historicalRow = events.FeatureRow(nextArrival);

    X_new = X_drift(historicalRow, inputNames);
    y_new = events.Lab_CA(nextArrival);

    X_train = [X_train; X_new];
    y_train = [y_train; y_new];

    updateCount = updateCount + 1;
    nextArrival = nextArrival + 1;
end

% Final adaptive model includes all received drift labels.
adaptiveModel = fitrgp( ...
    X_train, ...
    y_train, ...
    'KernelFunction', 'squaredexponential', ...
    'BasisFunction', 'constant', ...
    'FitMethod', 'exact', ...
    'PredictMethod', 'exact', ...
    'Standardize', true);

%% 6. Calculate adaptive evaluation metrics
actual = events.Lab_CA;

adaptiveError = actual - adaptivePredictions;

adaptive.RMSE = sqrt(mean(adaptiveError.^2));
adaptive.MAE = mean(abs(adaptiveError));

SST = sum((actual - mean(actual)).^2);

if SST > 0
    adaptive.R2 = 1 - sum(adaptiveError.^2) / SST;
else
    adaptive.R2 = NaN;
end

adaptive.predictions = adaptivePredictions;
adaptive.prediction_std = adaptiveStd;
adaptive.actual = actual;
adaptive.sample_time = events.SampleTime;
adaptive.training_count = trainingCount;
adaptive.updates_before_prediction = updatesBeforePrediction;
adaptive.final_training_count = numel(y_train);
adaptive.total_updates = updateCount;

%% 7. Compare against static GPR
staticPredictions = staticResults.predictions(:);

staticError = actual - staticPredictions;

comparison.Static_RMSE = ...
    sqrt(mean(staticError.^2));

comparison.Static_MAE = ...
    mean(abs(staticError));

comparison.Adaptive_RMSE = adaptive.RMSE;
comparison.Adaptive_MAE = adaptive.MAE;

comparison.Static_R2 = staticResults.R2;
comparison.Adaptive_R2 = adaptive.R2;

%% 8. Create prediction comparison table
predictionTable = table( ...
    events.SampleTime, ...
    events.ArrivalTime, ...
    actual, ...
    staticPredictions, ...
    adaptivePredictions, ...
    adaptiveStd, ...
    trainingCount, ...
    'VariableNames', { ...
        'SampleTime', ...
        'LabelArrivalTime', ...
        'Actual_CA', ...
        'Static_Prediction', ...
        'Adaptive_Prediction', ...
        'Adaptive_Prediction_Std', ...
        'TrainingSamples'});

%% 9. Save experiment
outputFile = fullfile(dataFolder, ...
    'CSTR_Adaptive_GPR_Results.mat');

save(outputFile, ...
    'adaptiveModel', ...
    'adaptive', ...
    'comparison', ...
    'predictionTable', ...
    'inputNames', ...
    '-v7.3');

%% 10. Display results
fprintf('\n========================================\n');
fprintf('STATIC VS ADAPTIVE GPR RESULTS\n');
fprintf('========================================\n');

fprintf('\nStatic GPR:\n');
fprintf('RMSE: %.4f kmol/m^3\n', comparison.Static_RMSE);
fprintf('MAE:  %.4f kmol/m^3\n', comparison.Static_MAE);
fprintf('R2:   %.4f\n', comparison.Static_R2);

fprintf('\nAdaptive GPR:\n');
fprintf('RMSE: %.4f kmol/m^3\n', comparison.Adaptive_RMSE);
fprintf('MAE:  %.4f kmol/m^3\n', comparison.Adaptive_MAE);
fprintf('R2:   %.4f\n', comparison.Adaptive_R2);

fprintf('\nFinal adaptive training samples: %d\n', ...
    adaptive.final_training_count);

fprintf('Total delayed-label updates: %d\n', ...
    adaptive.total_updates);

fprintf('\nPrediction comparison:\n');
disp(predictionTable);

fprintf('\nSaved results:\n%s\n', outputFile);

fprintf('\nADAPTIVE GPR EXPERIMENT COMPLETED\n');
fprintf('========================================\n');