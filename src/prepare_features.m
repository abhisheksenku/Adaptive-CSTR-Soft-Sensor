%% PREPARE FEATURES FOR CSTR SOFT SENSOR
% Uses only measured signals as ML inputs.
% True reactor concentration is retained as the prediction target.

clc;

%% 1. Load simulation datasets
dataFolder = 'D:\Projects\softsensor\data';

baselineFile = fullfile(dataFolder, ...
    'CSTR_Corrected_Baseline.mat');

driftFile = fullfile(dataFolder, ...
    'CSTR_Concept_Drift.mat');

assert(isfile(baselineFile), 'Baseline dataset not found.');
assert(isfile(driftFile), 'Drift dataset not found.');

B = load(baselineFile, 'baseline');
D = load(driftFile, 'drift');

baseline = B.baseline;
drift = D.drift;

%% 2. Prepare baseline features
[X_baseline, y_baseline, t_baseline] = ...
    buildFeatures( ...
        baseline.time, ...
        baseline.measured_T, ...
        baseline.measured_CAf, ...
        baseline.true_CA);

%% 3. Prepare drift features
[X_drift, y_drift, t_drift] = ...
    buildFeatures( ...
        drift.time, ...
        drift.measured_T, ...
        drift.measured_CAf, ...
        drift.true_CA);

%% 4. Verify feature structure
assert(isequal(X_baseline.Properties.VariableNames, ...
               X_drift.Properties.VariableNames), ...
       'Baseline and drift feature columns do not match.');

assert(all(isfinite(table2array(X_baseline)), 'all'), ...
    'Baseline features contain invalid values.');

assert(all(isfinite(table2array(X_drift)), 'all'), ...
    'Drift features contain invalid values.');

assert(all(isfinite(y_baseline)), ...
    'Baseline targets contain invalid values.');

assert(all(isfinite(y_drift)), ...
    'Drift targets contain invalid values.');

%% 5. Save prepared datasets
features = struct();

features.X_baseline = X_baseline;
features.y_baseline = y_baseline;
features.time_baseline = t_baseline;

features.X_drift = X_drift;
features.y_drift = y_drift;
features.time_drift = t_drift;

features.feature_names = ...
    X_baseline.Properties.VariableNames;

features.target_name = 'true_CA';

outputFile = fullfile(dataFolder, ...
    'CSTR_Feature_Datasets.mat');

save(outputFile, 'features', '-v7.3');

%% 6. Display results
fprintf('\n========================================\n');
fprintf('FEATURE ENGINEERING COMPLETED\n');
fprintf('========================================\n');

fprintf('\nNumber of features: %d\n', width(X_baseline));

fprintf('Baseline samples: %d\n', height(X_baseline));
fprintf('Drift samples: %d\n', height(X_drift));

fprintf('\nFeature columns:\n');

disp(features.feature_names');

fprintf('\nBaseline target range: %.4f to %.4f\n', ...
    min(y_baseline), max(y_baseline));

fprintf('Drift target range: %.4f to %.4f\n', ...
    min(y_drift), max(y_drift));

fprintf('\nSaved dataset:\n%s\n', outputFile);

fprintf('\nTrue reactor concentration is used only as target.\n');
fprintf('========================================\n');


%% LOCAL FUNCTION: FEATURE CONSTRUCTION
function [X, y, t] = buildFeatures(time, measured_T, measured_CAf, true_CA)

    t = time(:);
    T = measured_T(:);
    CAf = measured_CAf(:);
    y_all = true_CA(:);

    %% Validate dimensions
    n = numel(t);

    assert(numel(T) == n, 'Temperature length mismatch.');
    assert(numel(CAf) == n, 'Feed concentration length mismatch.');
    assert(numel(y_all) == n, 'Target length mismatch.');

    assert(all(diff(t) > 0), ...
        'Time vector must be strictly increasing.');

    %% Past measurement lags
    T_lag_1 = T;
    T_lag_2 = T;
    T_lag_5 = T;
    T_lag_10 = T;

    CAf_lag_1 = CAf;
    CAf_lag_2 = CAf;
    CAf_lag_5 = CAf;
    CAf_lag_10 = CAf;

    lags = [1 2 5 10];

    for k = lags
        T_lag = T;
        CAf_lag = CAf;

        T_lag(k+1:end) = T(1:end-k);
        CAf_lag(k+1:end) = CAf(1:end-k);

        switch k
            case 1
                T_lag_1 = T_lag;
                CAf_lag_1 = CAf_lag;
            case 2
                T_lag_2 = T_lag;
                CAf_lag_2 = CAf_lag;
            case 5
                T_lag_5 = T_lag;
                CAf_lag_5 = CAf_lag;
            case 10
                T_lag_10 = T_lag;
                CAf_lag_10 = CAf_lag;
        end
    end

    %% Past-only rolling statistics
    T_mean_5 = movmean(T, [9 0]);
    CAf_mean_5 = movmean(CAf, [9 0]);

    %% Backward rate of change
    dT_dt = [0; diff(T) ./ diff(t)];
    dCAf_dt = [0; diff(CAf) ./ diff(t)];

    %% Construct feature table
    X_all = table( ...
        T, ...
        CAf, ...
        T_lag_1, ...
        T_lag_2, ...
        T_lag_5, ...
        T_lag_10, ...
        CAf_lag_1, ...
        CAf_lag_2, ...
        CAf_lag_5, ...
        CAf_lag_10, ...
        T_mean_5, ...
        CAf_mean_5, ...
        dT_dt, ...
        dCAf_dt, ...
        'VariableNames', { ...
            'Measured_T', ...
            'Measured_CAf', ...
            'T_Lag_1', ...
            'T_Lag_2', ...
            'T_Lag_5', ...
            'T_Lag_10', ...
            'CAf_Lag_1', ...
            'CAf_Lag_2', ...
            'CAf_Lag_5', ...
            'CAf_Lag_10', ...
            'T_Mean_5s', ...
            'CAf_Mean_5s', ...
            'dT_dt', ...
            'dCAf_dt'});

    %% Remove initial rows without complete lag history
    validRows = 11:n;

    X = X_all(validRows, :);
    y = y_all(validRows);
    t = t(validRows);

end