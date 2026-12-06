%% EVALUATE REPEATED CATALYST EXPERIMENTS
% Adaptive GPR soft sensor evaluation
%
% Experimental design:
%   4 catalyst degradation scenarios
%   10 repeated noise realizations per scenario
%   40 total simulation runs
%   35 baseline training samples
%   35 drift evaluation samples
%   20-minute laboratory reporting delay
%
% Inputs:
%   Measured reactor temperature
%   Measured feed concentration
%
% Target:
%   True reactor concentration (CA)
%
% Models:
%   Static Gaussian Process Regression
%   Adaptive Gaussian Process Regression
%
% Statistical analysis:
%   Mean and standard deviation
%   Paired RMSE differences
%   95% confidence intervals
%   Paired t-test
%   Wilcoxon signed-rank test

clearvars -except ans;
clc;

fprintf('\n');
fprintf('====================================================\n');
fprintf('REPEATED CATALYST EXPERIMENTS: ML EVALUATION\n');
fprintf('====================================================\n');

%% 1. PROJECT PATHS

scriptPath = mfilename('fullpath');
srcFolder = fileparts(scriptPath);
projectRoot = fileparts(srcFolder);

dataFolder = fullfile(projectRoot, 'data');

repeatedFolder = fullfile(dataFolder, ...
    'repeated_catalyst_runs');

resultsFolder = fullfile(projectRoot, ...
    'results', 'metrics');

if ~exist(resultsFolder, 'dir')
    mkdir(resultsFolder);
end

featureFilePath = fullfile(dataFolder, ...
    'CSTR_Feature_Datasets.mat');

repeatedFilePath = fullfile(repeatedFolder, ...
    'CSTR_Repeated_Catalyst_Experiments.mat');

if ~isfile(featureFilePath)
    error('Feature dataset not found: %s', featureFilePath);
end

if ~isfile(repeatedFilePath)
    error('Repeated experiment dataset not found: %s', ...
        repeatedFilePath);
end

%% 2. LOAD BASELINE FEATURE DATA

fprintf('\n============================================\n');
fprintf('BASELINE TRAINING DATA PREPARATION\n');
fprintf('============================================\n');

featureFile = load(featureFilePath);

if ~isfield(featureFile, 'features')
    error('Expected structure "features" not found in feature MAT file.');
end

baselineData = featureFile.features;

requiredFields = {
    'X_baseline'
    'y_baseline'
    'time_baseline'
};

for k = 1:numel(requiredFields)

    if ~isfield(baselineData, requiredFields{k})
        error('Missing baseline field: %s', requiredFields{k});
    end

end

% Convert the first two features to a numeric matrix.
% Feature 1: measured reactor temperature
% Feature 2: measured feed concentration

baselineFeatureTable = baselineData.X_baseline;

if istable(baselineFeatureTable)

    baselineFeatures = table2array( ...
        baselineFeatureTable(:, 1:2));

else

    baselineFeatures = baselineFeatureTable(:, 1:2);

end

baselineTime = baselineData.time_baseline(:);
baselineTarget = baselineData.y_baseline(:);

if size(baselineFeatures, 1) ~= numel(baselineTime)
    error('Baseline feature and time dimensions do not match.');
end

if numel(baselineTarget) ~= numel(baselineTime)
    error('Baseline target and time dimensions do not match.');
end

%% 3. DEFINE COMMON SAMPLING TIMES

sampleTimes = (600:600:21000)';

numberOfSamples = numel(sampleTimes);

% Reporting delay: 20 minutes
reportingDelay = 1200;

% Interpolate baseline training data at common timestamps.

X_train = interp1( ...
    baselineTime, ...
    baselineFeatures, ...
    sampleTimes, ...
    'linear');

y_train = interp1( ...
    baselineTime, ...
    baselineTarget, ...
    sampleTimes, ...
    'linear');

if any(~isfinite(X_train), 'all') || ...
        any(~isfinite(y_train))

    error('Invalid values detected in baseline training data.');

end

fprintf('Baseline training samples: %d\n', size(X_train, 1));
fprintf('Input features: %d\n', size(X_train, 2));
fprintf('Evaluation timestamps: %d\n', numberOfSamples);
fprintf('Reporting delay: %d seconds (%d minutes)\n', ...
    reportingDelay, reportingDelay / 60);

%% 4. LOAD REPEATED CATALYST EXPERIMENTS

fprintf('\n============================================\n');
fprintf('LOADING REPEATED SIMULATION DATA\n');
fprintf('============================================\n');

repeatedFile = load(repeatedFilePath);

if ~isfield(repeatedFile, 'allResults')
    error('The repeated MAT file does not contain allResults.');
end

allResults = repeatedFile.allResults;

%% 5. DEFINE EXPERIMENTAL SCENARIOS

scenarioNames = {
    'D1_Mild'
    'D2_Moderate'
    'D3_Severe'
    'D4_Existing'
};

degradationLevels = [10 20 30 40];

numberOfReplicates = 10;
numberOfScenarios = numel(scenarioNames);

numberOfRuns = numberOfReplicates * numberOfScenarios;

fprintf('Scenarios: %d\n', numberOfScenarios);
fprintf('Replicates per scenario: %d\n', numberOfReplicates);
fprintf('Expected total runs: %d\n', numberOfRuns);

%% 6. PREALLOCATE RESULT STORAGE

perRunResults = struct([]);

runCounter = 0;

summaryRows = cell(numberOfRuns, 16);

%% 7. RUN STATIC AND ADAPTIVE GPR EVALUATION

fprintf('\n');
fprintf('====================================================\n');
fprintf('STARTING GPR EVALUATION\n');
fprintf('====================================================\n');

for scenarioIndex = 1:numberOfScenarios

    scenarioName = scenarioNames{scenarioIndex};

    degradation = degradationLevels(scenarioIndex);

    fprintf('\n--------------------------------------------\n');
    fprintf('SCENARIO: %s (%d%% degradation)\n', ...
        scenarioName, degradation);
    fprintf('--------------------------------------------\n');

    for replicate = 1:numberOfReplicates

        runCounter = runCounter + 1;

        runName = sprintf('R%02d_%s', ...
            replicate, scenarioName);

        fprintf('\nRun %d/%d: %s\n', ...
            runCounter, numberOfRuns, runName);

        %% 7.1 Retrieve simulation data

        if ~isfield(allResults, runName)

            error('Missing simulation result: %s', runName);

        end

        runData = allResults.(runName);

        %% 7.2 Extract time and measured signals

        simulationTime = getSignal(runData, ...
            {'time', 'tout', 'Time'});

        measuredT = getSignal(runData, ...
            {'measured_T', 'measuredT', 'Measured_T'});

        measuredCAf = getSignal(runData, ...
            {'measured_CAf', 'measured_CAf_signal', ...
             'measuredCAf', 'Measured_CAf'});

        trueCA = getSignal(runData, ...
            {'true_CA', 'trueCA', 'CA_true', 'True_CA'});

        simulationTime = simulationTime(:);
        measuredT = measuredT(:);
        measuredCAf = measuredCAf(:);
        trueCA = trueCA(:);

        %% 7.3 Validate simulation data

        if numel(simulationTime) ~= numel(measuredT) || ...
                numel(simulationTime) ~= numel(measuredCAf) || ...
                numel(simulationTime) ~= numel(trueCA)

            error('Signal dimensions do not match for %s.', runName);

        end

        if any(diff(simulationTime) <= 0)
            error('Simulation time must be strictly increasing: %s', ...
                runName);
        end

        %% 7.4 Prepare drift evaluation data

        X_test_full = [measuredT, measuredCAf];

        X_test = interp1( ...
            simulationTime, ...
            X_test_full, ...
            sampleTimes, ...
            'linear');

        y_test = interp1( ...
            simulationTime, ...
            trueCA, ...
            sampleTimes, ...
            'linear');

        if any(~isfinite(X_test), 'all') || ...
                any(~isfinite(y_test))

            error('Invalid evaluation data in %s.', runName);

        end

        %% 7.5 Train static GPR

        staticModel = fitrgp( ...
            X_train, ...
            y_train, ...
            'KernelFunction', 'squaredexponential', ...
            'BasisFunction', 'constant', ...
            'FitMethod', 'exact', ...
            'PredictMethod', 'exact', ...
            'Standardize', true);

        [staticPrediction, ~] = predict( ...
            staticModel, X_test);

        %% 7.6 Initialize adaptive GPR

        X_adaptive = X_train;
        y_adaptive = y_train;

        adaptivePrediction = nan(numberOfSamples, 1);

        arrivalTimes = sampleTimes + reportingDelay;

        updatesBeforePrediction = zeros(numberOfSamples, 1);

        processedLabels = false(numberOfSamples, 1);

        %% 7.7 Prequential adaptive evaluation

        for sampleIndex = 1:numberOfSamples

            currentTime = sampleTimes(sampleIndex);

            % First incorporate labels that arrived strictly
            % before the current prediction timestamp.

            arrivedBefore = ...
                arrivalTimes < currentTime & ...
                ~processedLabels;

            arrivedIndices = find(arrivedBefore);

            if ~isempty(arrivedIndices)

                X_adaptive = [
                    X_adaptive
                    X_test(arrivedIndices, :)
                ];

                y_adaptive = [
                    y_adaptive
                    y_test(arrivedIndices)
                ];

                processedLabels(arrivedIndices) = true;

            end

            updatesBeforePrediction(sampleIndex) = ...
                sum(processedLabels);

            % Retrain adaptive GPR using available labels.

            adaptiveModel = fitrgp( ...
                X_adaptive, ...
                y_adaptive, ...
                'KernelFunction', 'squaredexponential', ...
                'BasisFunction', 'constant', ...
                'FitMethod', 'exact', ...
                'PredictMethod', 'exact', ...
                'Standardize', true);

            % Predict before incorporating any label that
            % arrives exactly at the current timestamp.

            adaptivePrediction(sampleIndex) = predict( ...
                adaptiveModel, ...
                X_test(sampleIndex, :));

            % Incorporate labels arriving exactly at the
            % current timestamp only after prediction.

            arrivedAtCurrent = ...
                arrivalTimes == currentTime & ...
                ~processedLabels;

            exactIndices = find(arrivedAtCurrent);

            if ~isempty(exactIndices)

                X_adaptive = [
                    X_adaptive
                    X_test(exactIndices, :)
                ];

                y_adaptive = [
                    y_adaptive
                    y_test(exactIndices)
                ];

                processedLabels(exactIndices) = true;

            end

        end

        %% 7.8 Calculate prediction metrics

        staticRMSE = sqrt(mean( ...
            (y_test - staticPrediction).^2));

        adaptiveRMSE = sqrt(mean( ...
            (y_test - adaptivePrediction).^2));

        staticMAE = mean(abs( ...
            y_test - staticPrediction));

        adaptiveMAE = mean(abs( ...
            y_test - adaptivePrediction));

        staticR2 = calculateR2(y_test, staticPrediction);

        adaptiveR2 = calculateR2(y_test, adaptivePrediction);

        if staticRMSE > 0

            rmseImprovement = ...
                100 * (staticRMSE - adaptiveRMSE) / staticRMSE;

        else

            rmseImprovement = NaN;

        end

        if staticMAE > 0

            maeImprovement = ...
                100 * (staticMAE - adaptiveMAE) / staticMAE;

        else

            maeImprovement = NaN;

        end

        %% 7.9 Save individual run results

        perRunResults(runCounter).Run = runName;
        perRunResults(runCounter).Scenario = scenarioName;
        perRunResults(runCounter).DegradationPercent = degradation;
        perRunResults(runCounter).Replicate = replicate;

        perRunResults(runCounter).Static_RMSE = staticRMSE;
        perRunResults(runCounter).Adaptive_RMSE = adaptiveRMSE;

        perRunResults(runCounter).Static_MAE = staticMAE;
        perRunResults(runCounter).Adaptive_MAE = adaptiveMAE;

        perRunResults(runCounter).Static_R2 = staticR2;
        perRunResults(runCounter).Adaptive_R2 = adaptiveR2;

        perRunResults(runCounter).RMSE_Improvement_Percent = ...
            rmseImprovement;

        perRunResults(runCounter).MAE_Improvement_Percent = ...
            maeImprovement;

        perRunResults(runCounter).Updates_Before_Prediction = ...
            updatesBeforePrediction;

        perRunResults(runCounter).Total_Processed_Labels = ...
            sum(processedLabels);

        perRunResults(runCounter).Final_Training_Samples = ...
            size(X_adaptive, 1);

        perRunResults(runCounter).Sample_Times = sampleTimes;

        perRunResults(runCounter).True_CA = y_test;

        perRunResults(runCounter).Static_Prediction = ...
            staticPrediction;

        perRunResults(runCounter).Adaptive_Prediction = ...
            adaptivePrediction;

        %% 7.10 Store CSV row

        summaryRows(runCounter, :) = {
            runName
            scenarioName
            degradation
            replicate
            staticRMSE
            adaptiveRMSE
            staticMAE
            adaptiveMAE
            staticR2
            adaptiveR2
            rmseImprovement
            maeImprovement
            sum(processedLabels)
            size(X_adaptive, 1)
            reportingDelay
            numberOfSamples
        };

        fprintf('Static RMSE:   %.5f\n', staticRMSE);
        fprintf('Adaptive RMSE: %.5f\n', adaptiveRMSE);
        fprintf('RMSE improvement: %.2f%%\n', rmseImprovement);

        fprintf('Processed labels: %d\n', sum(processedLabels));

    end

end

%% 8. CREATE PER-RUN RESULTS TABLE

fprintf('\n============================================\n');
fprintf('CREATING PER-RUN RESULTS\n');
fprintf('============================================\n');

perRunTable = cell2table(summaryRows, ...
    'VariableNames', {
        'Run'
        'Scenario'
        'Degradation_Percent'
        'Replicate'
        'Static_RMSE'
        'Adaptive_RMSE'
        'Static_MAE'
        'Adaptive_MAE'
        'Static_R2'
        'Adaptive_R2'
        'RMSE_Improvement_Percent'
        'MAE_Improvement_Percent'
        'Total_Processed_Labels'
        'Final_Training_Samples'
        'Reporting_Delay_Seconds'
        'Evaluation_Samples'
    });

disp(perRunTable);

%% 9. AGGREGATE RESULTS BY SCENARIO

fprintf('\n============================================\n');
fprintf('SCENARIO-WISE AGGREGATE RESULTS\n');
fprintf('============================================\n');

aggregateRows = cell(numberOfScenarios, 21);

statisticalResults = struct([]);

for scenarioIndex = 1:numberOfScenarios

    scenarioName = scenarioNames{scenarioIndex};

    degradation = degradationLevels(scenarioIndex);

    scenarioData = perRunTable( ...
        strcmp(perRunTable.Scenario, scenarioName), :);

    %% Extract paired metrics

    staticRMSE = scenarioData.Static_RMSE;
    adaptiveRMSE = scenarioData.Adaptive_RMSE;

    staticMAE = scenarioData.Static_MAE;
    adaptiveMAE = scenarioData.Adaptive_MAE;

    staticR2 = scenarioData.Static_R2;
    adaptiveR2 = scenarioData.Adaptive_R2;

    rmseImprovement = ...
        scenarioData.RMSE_Improvement_Percent;

    maeImprovement = ...
        scenarioData.MAE_Improvement_Percent;

    %% Calculate means and standard deviations

    meanStaticRMSE = mean(staticRMSE);
    sdStaticRMSE = std(staticRMSE);

    meanAdaptiveRMSE = mean(adaptiveRMSE);
    sdAdaptiveRMSE = std(adaptiveRMSE);

    meanStaticMAE = mean(staticMAE);
    sdStaticMAE = std(staticMAE);

    meanAdaptiveMAE = mean(adaptiveMAE);
    sdAdaptiveMAE = std(adaptiveMAE);

    meanStaticR2 = mean(staticR2);
    sdStaticR2 = std(staticR2);

    meanAdaptiveR2 = mean(adaptiveR2);
    sdAdaptiveR2 = std(adaptiveR2);

    meanRMSEImprovement = mean(rmseImprovement);
    sdRMSEImprovement = std(rmseImprovement);

    meanMAEImprovement = mean(maeImprovement);
    sdMAEImprovement = std(maeImprovement);

    %% Paired RMSE statistical analysis

    pairedDifference = staticRMSE - adaptiveRMSE;

    meanDifference = mean(pairedDifference);
    sdDifference = std(pairedDifference);

    standardError = sdDifference / sqrt(numel(pairedDifference));

    degreesFreedom = numel(pairedDifference) - 1;

    if standardError > 0

        criticalValue = tinv(0.975, degreesFreedom);

        ciLower = meanDifference - criticalValue * standardError;

        ciUpper = meanDifference + criticalValue * standardError;

        [~, pValueT] = ttest(staticRMSE, adaptiveRMSE);

    else

        ciLower = meanDifference;
        ciUpper = meanDifference;

        if meanDifference == 0
            pValueT = 1;
        else
            pValueT = 0;
        end

    end

    %% Wilcoxon signed-rank test

    if any(pairedDifference ~= 0)

        pValueWilcoxon = signrank(pairedDifference);

    else

        pValueWilcoxon = 1;

    end

    %% Store aggregate row

    aggregateRows(scenarioIndex, :) = {

        scenarioName
        degradation
        numel(staticRMSE)

        meanStaticRMSE
        sdStaticRMSE

        meanAdaptiveRMSE
        sdAdaptiveRMSE

        meanStaticMAE
        sdStaticMAE

        meanAdaptiveMAE
        sdAdaptiveMAE

        meanStaticR2
        sdStaticR2

        meanAdaptiveR2
        sdAdaptiveR2

        meanRMSEImprovement
        sdRMSEImprovement

        meanMAEImprovement
        sdMAEImprovement

        meanDifference
        sdDifference

    };

    %% Store statistical test results

    statisticalResults(scenarioIndex).Scenario = scenarioName;

    statisticalResults(scenarioIndex).Degradation_Percent = ...
        degradation;

    statisticalResults(scenarioIndex).N = ...
        numel(pairedDifference);

    statisticalResults(scenarioIndex).Mean_RMSE_Difference = ...
        meanDifference;

    statisticalResults(scenarioIndex).SD_RMSE_Difference = ...
        sdDifference;

    statisticalResults(scenarioIndex).CI95_Lower = ciLower;

    statisticalResults(scenarioIndex).CI95_Upper = ciUpper;

    statisticalResults(scenarioIndex).Paired_T_Test_p = pValueT;

    statisticalResults(scenarioIndex).Wilcoxon_p = ...
        pValueWilcoxon;

    statisticalResults(scenarioIndex).Adaptive_Better_Count = ...
        sum(pairedDifference > 0);

    statisticalResults(scenarioIndex).Static_Better_Count = ...
        sum(pairedDifference < 0);

    statisticalResults(scenarioIndex).Equal_Count = ...
        sum(pairedDifference == 0);

end

%% 10. CREATE AGGREGATE TABLE

aggregateTable = cell2table(aggregateRows, ...
    'VariableNames', {

        'Scenario'
        'Degradation_Percent'
        'N'

        'Static_RMSE_Mean'
        'Static_RMSE_SD'

        'Adaptive_RMSE_Mean'
        'Adaptive_RMSE_SD'

        'Static_MAE_Mean'
        'Static_MAE_SD'

        'Adaptive_MAE_Mean'
        'Adaptive_MAE_SD'

        'Static_R2_Mean'
        'Static_R2_SD'

        'Adaptive_R2_Mean'
        'Adaptive_R2_SD'

        'RMSE_Improvement_Mean_Percent'
        'RMSE_Improvement_SD_Percent'

        'MAE_Improvement_Mean_Percent'
        'MAE_Improvement_SD_Percent'

        'Paired_RMSE_Difference_Mean'
        'Paired_RMSE_Difference_SD'

    });

disp(aggregateTable);

%% 11. CREATE STATISTICAL TEST TABLE

statisticalTable = struct2table(statisticalResults);

fprintf('\n============================================\n');
fprintf('PAIRED STATISTICAL TEST RESULTS\n');
fprintf('============================================\n');

disp(statisticalTable);

%% 12. SAVE RESULTS

fprintf('\n============================================\n');
fprintf('SAVING RESULTS\n');
fprintf('============================================\n');

perRunCSV = fullfile(resultsFolder, ...
    'Repeated_Catalyst_ML_Per_Run.csv');

aggregateCSV = fullfile(resultsFolder, ...
    'Repeated_Catalyst_ML_Aggregate.csv');

statisticalCSV = fullfile(resultsFolder, ...
    'Repeated_Catalyst_ML_Statistical_Tests.csv');

outputMAT = fullfile(dataFolder, ...
    'CSTR_Repeated_Catalyst_ML_Results.mat');

writetable(perRunTable, perRunCSV);

writetable(aggregateTable, aggregateCSV);

writetable(statisticalTable, statisticalCSV);

save(outputMAT, ...
    'perRunResults', ...
    'perRunTable', ...
    'aggregateTable', ...
    'statisticalResults', ...
    'statisticalTable', ...
    'sampleTimes', ...
    'reportingDelay', ...
    'X_train', ...
    'y_train', ...
    '-v7.3');

fprintf('Saved per-run results:\n%s\n', perRunCSV);

fprintf('\nSaved aggregate results:\n%s\n', aggregateCSV);

fprintf('\nSaved statistical tests:\n%s\n', statisticalCSV);

fprintf('\nSaved complete MAT results:\n%s\n', outputMAT);

%% 13. FINAL SUMMARY

fprintf('\n');
fprintf('====================================================\n');
fprintf('REPEATED CATALYST ML EVALUATION COMPLETED\n');
fprintf('====================================================\n');

fprintf('Total simulation runs evaluated: %d\n', runCounter);

fprintf('Catalyst scenarios: %d\n', numberOfScenarios);

fprintf('Replicates per scenario: %d\n', numberOfReplicates);

fprintf('Evaluation points per run: %d\n', numberOfSamples);

fprintf('Laboratory reporting delay: %d minutes\n', ...
    reportingDelay / 60);

fprintf('\nScenario-wise mean RMSE improvement:\n');

for k = 1:numberOfScenarios

    fprintf('%s: %.2f%%\n', ...
        aggregateTable.Scenario{k}, ...
        aggregateTable.RMSE_Improvement_Mean_Percent(k));

end

fprintf('\nAll evaluation files saved successfully.\n');

%% ====================================================
% LOCAL FUNCTIONS
% =====================================================

function values = getSignal(data, candidateNames)

    % Extract a signal from a structure using candidate field names.
    % Supports numeric vectors, timeseries, and structures containing
    % time/signals.values.

    values = [];

    for k = 1:numel(candidateNames)

        fieldName = candidateNames{k};

        if isstruct(data) && isfield(data, fieldName)

            raw = data.(fieldName);

            values = convertSignal(raw);

            if ~isempty(values)
                return;
            end

        end

    end

    availableFields = '';

    if isstruct(data)

        availableFields = strjoin(fieldnames(data), ', ');

    end

    error(['Could not locate signal. Tried: %s. ' ...
        'Available fields: %s'], ...
        strjoin(candidateNames, ', '), availableFields);

end


function values = convertSignal(raw)

    if isa(raw, 'timeseries')

        values = raw.Data;

    elseif istimetable(raw)

        values = raw.Variables;

    elseif isnumeric(raw)

        values = raw;

    elseif isstruct(raw)

        if isfield(raw, 'Data')

            values = raw.Data;

        elseif isfield(raw, 'signals') && ...
                isfield(raw.signals, 'values')

            values = raw.signals.values;

        else

            values = [];

        end

    else

        values = [];

    end

    if ~isempty(values)

        values = squeeze(values);

        if ~isnumeric(values)
            values = [];
        end

    end

end


function R2 = calculateR2(actual, predicted)

    actual = actual(:);
    predicted = predicted(:);

    ssResidual = sum((actual - predicted).^2);

    ssTotal = sum((actual - mean(actual)).^2);

    if ssTotal == 0

        R2 = NaN;

    else

        R2 = 1 - ssResidual / ssTotal;

    end

end