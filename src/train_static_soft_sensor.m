%% STATIC GAUSSIAN PROCESS REGRESSION SOFT SENSOR
% Train on baseline laboratory labels.
% Evaluate on catalyst-drift laboratory labels.
% No drift labels are used during training.

clc;

%% 1. Load feature and laboratory datasets
dataFolder = 'D:\Projects\softsensor\data';

F = load(fullfile(dataFolder, ...
    'CSTR_Feature_Datasets.mat'), 'features');

L = load(fullfile(dataFolder, ...
    'CSTR_Delayed_Laboratory_Labels.mat'), 'lab');

features = F.features;
lab = L.lab;

%% 2. Select measured input features
inputNames = {'Measured_T', 'Measured_CAf'};

% Retrieve historical feature rows corresponding to lab samples
X_train = features.X_baseline( ...
    lab.baseline.FeatureRow, inputNames);

y_train = lab.baseline.Lab_CA;

X_test = features.X_drift( ...
    lab.drift.FeatureRow, inputNames);

y_test = lab.drift.Lab_CA;

%% 3. Validate training and testing data
assert(height(X_train) == numel(y_train), ...
    'Training feature and target dimensions do not match.');

assert(height(X_test) == numel(y_test), ...
    'Testing feature and target dimensions do not match.');

assert(all(isfinite(table2array(X_train)), 'all'), ...
    'Invalid training features.');

assert(all(isfinite(table2array(X_test)), 'all'), ...
    'Invalid testing features.');

%% 4. Train static GPR model
fprintf('\n========================================\n');
fprintf('TRAINING STATIC GPR SOFT SENSOR\n');
fprintf('========================================\n');

fprintf('Training samples: %d\n', height(X_train));
fprintf('Testing samples: %d\n', height(X_test));
fprintf('Input features: %d\n', width(X_train));

staticModel = fitrgp( ...
    X_train, ...
    y_train, ...
    'KernelFunction', 'squaredexponential', ...
    'BasisFunction', 'constant', ...
    'FitMethod', 'exact', ...
    'PredictMethod', 'exact', ...
    'Standardize', true);

fprintf('\nGPR training completed.\n');

%% 5. Predict reactor concentration under drift
[y_pred, y_std] = predict(staticModel, X_test);

%% 6. Calculate evaluation metrics
residual = y_test - y_pred;

results.RMSE = sqrt(mean(residual.^2));
results.MAE = mean(abs(residual));

SST = sum((y_test - mean(y_test)).^2);

if SST > 0
    results.R2 = 1 - sum(residual.^2) / SST;
else
    results.R2 = NaN;
end

results.predictions = y_pred;
results.actual = y_test;
results.prediction_std = y_std;

results.sample_time = lab.drift.SampleTime;
results.input_names = inputNames;

%% 7. Save model and evaluation results
outputFile = fullfile(dataFolder, ...
    'CSTR_Static_GPR_Results.mat');

save(outputFile, ...
    'staticModel', 'results', 'inputNames', '-v7.3');

%% 8. Display results
fprintf('\n========================================\n');
fprintf('STATIC SOFT SENSOR EVALUATION\n');
fprintf('========================================\n');

fprintf('Training samples: %d\n', height(X_train));
fprintf('Testing samples: %d\n', height(X_test));

fprintf('RMSE: %.4f kmol/m^3\n', results.RMSE);
fprintf('MAE:  %.4f kmol/m^3\n', results.MAE);
fprintf('R2:   %.4f\n', results.R2);

fprintf('\nActual vs predicted concentration:\n');

disp(table( ...
    lab.drift.SampleTime, ...
    y_test, ...
    y_pred, ...
    y_std, ...
    'VariableNames', { ...
        'SampleTime', ...
        'Actual_CA', ...
        'Predicted_CA', ...
        'Prediction_Std'}));

fprintf('\nModel saved:\n%s\n', outputFile);

fprintf('\nSTATIC GPR EXPERIMENT COMPLETED\n');
fprintf('========================================\n');