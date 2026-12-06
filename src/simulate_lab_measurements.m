%% SIMULATE DELAYED LABORATORY MEASUREMENTS
% Creates sparse laboratory labels for baseline and drift datasets.
% Each label is associated with its original sampling-time feature row.

clc;

%% 1. Load prepared feature datasets
dataFolder = 'D:\Projects\softsensor\data';

featureFile = fullfile(dataFolder, 'CSTR_Feature_Datasets.mat');

assert(isfile(featureFile), 'Feature dataset not found.');

S = load(featureFile, 'features');
features = S.features;

%% 2. Laboratory measurement configuration
lab.sampleInterval = 1800;  % 30 minutes
lab.reportingDelay = 1200;  % 20 minutes

% First sample at 30 minutes because the initial feature
% rows were removed to establish complete lag history.
lab.sampleTimes = ...
    (lab.sampleInterval:lab.sampleInterval:19800)';

fprintf('\n========================================\n');
fprintf('LABORATORY MEASUREMENT SIMULATION\n');
fprintf('========================================\n');

fprintf('Sampling interval: %d seconds\n', lab.sampleInterval);
fprintf('Reporting delay: %d seconds\n', lab.reportingDelay);

%% 3. Generate baseline laboratory events
lab.baseline = createLabEvents( ...
    features.time_baseline, ...
    features.y_baseline, ...
    lab.sampleTimes, ...
    lab.reportingDelay);

%% 4. Generate drift laboratory events
lab.drift = createLabEvents( ...
    features.time_drift, ...
    features.y_drift, ...
    lab.sampleTimes, ...
    lab.reportingDelay);

%% 5. Validate event schedules
assert(all(lab.baseline.ArrivalTime > ...
           lab.baseline.SampleTime), ...
       'Baseline labels must arrive after sampling.');

assert(all(lab.drift.ArrivalTime > ...
           lab.drift.SampleTime), ...
       'Drift labels must arrive after sampling.');

assert(all(ismember(lab.baseline.FeatureRow, ...
    (1:numel(features.time_baseline))')), ...
    'Invalid baseline feature row reference.');

assert(all(ismember(lab.drift.FeatureRow, ...
    (1:numel(features.time_drift))')), ...
    'Invalid drift feature row reference.');

%% 6. Save laboratory event schedules
lab.description = ...
    'Ideal simulated laboratory labels with fixed reporting delay';

outputFile = fullfile(dataFolder, ...
    'CSTR_Delayed_Laboratory_Labels.mat');

save(outputFile, 'lab', '-v7.3');

%% 7. Display results
fprintf('\nBASELINE LABORATORY EVENTS\n');
disp(lab.baseline);

fprintf('\nDRIFT LABORATORY EVENTS\n');
disp(lab.drift);

fprintf('\nBaseline label count: %d\n', height(lab.baseline));
fprintf('Drift label count: %d\n', height(lab.drift));

fprintf('\nFirst baseline sample: %.0f s\n', ...
    lab.baseline.SampleTime(1));

fprintf('First baseline label arrival: %.0f s\n', ...
    lab.baseline.ArrivalTime(1));

fprintf('\nSaved file:\n%s\n', outputFile);

fprintf('\nLABORATORY EVENT GENERATION COMPLETED\n');
fprintf('========================================\n');


%% LOCAL FUNCTION: CREATE LABORATORY EVENTS
function events = createLabEvents(time, trueCA, sampleTimes, delay)

    time = time(:);
    trueCA = trueCA(:);

    n = numel(sampleTimes);

    featureRows = zeros(n, 1);
    labValues = zeros(n, 1);

    for i = 1:n

        [timeDifference, row] = min(abs(time - sampleTimes(i)));

        assert(timeDifference <= 0.5, ...
            'No feature row found near laboratory sampling time %.2f.', ...
            sampleTimes(i));

        featureRows(i) = row;

        % Simulated laboratory result at the original sampling time
        labValues(i) = trueCA(row);

    end

    events = table( ...
        (1:n)', ...
        sampleTimes(:), ...
        sampleTimes(:) + delay, ...
        featureRows, ...
        labValues, ...
        'VariableNames', { ...
            'LabelID', ...
            'SampleTime', ...
            'ArrivalTime', ...
            'FeatureRow', ...
            'Lab_CA'});

end