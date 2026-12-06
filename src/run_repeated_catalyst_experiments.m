%% REPEATED CATALYST DEGRADATION EXPERIMENTS
% 10 independent noise realizations x 4 degradation scenarios
%
% Research:
% Adaptive Machine Learning-Based Soft Sensor for Nonlinear CSTRs
% Under Concept Drift and Delayed Laboratory Measurements
%
% Existing datasets are preserved.
% New datasets are saved in:
% data\repeated_catalyst_runs

clc;

%% 1. Initialize project

run('D:\Projects\softsensor\src\initialize_project.m');

projectDir = 'D:\Projects\softsensor';

model = 'Adaptive_CSTR_SoftSensor_Drift';

modelPath = fullfile(projectDir, ...
    'simulink', 'Adaptive_CSTR_SoftSensor_Drift.slx');

dataFolder = fullfile(projectDir, ...
    'data', 'repeated_catalyst_runs');

if ~exist(dataFolder, 'dir')
    mkdir(dataFolder);
end

load_system(modelPath);

% Validated MPC settings
nlobj.MV(1).Min = 280;
nlobj.MV(1).Max = 310;

simulationDuration = 21600;
driftStartTime = 7200;

%% 2. Locate noise blocks

noiseBlocks = find_system(model, ...
    'LookUnderMasks', 'all', ...
    'FollowLinks', 'on', ...
    'BlockType', 'RandomNumber');

temperatureBlock = '';
feedBlock = '';

for i = 1:numel(noiseBlocks)

    blockName = strtrim(get_param(noiseBlocks{i}, 'Name'));

    if strcmp(blockName, 'Temperature_Noise')
        temperatureBlock = noiseBlocks{i};
    elseif strcmp(blockName, 'Feed Concentration_Noise')
        feedBlock = noiseBlocks{i};
    end

end

assert(~isempty(temperatureBlock), ...
    'Temperature noise block not found.');

assert(~isempty(feedBlock), ...
    'Feed concentration noise block not found.');

%% 3. Define experimental scenarios

scenarioNames = {
    'D1_Mild'
    'D2_Moderate'
    'D3_Severe'
    'D4_Existing'
};

finalActivities = [0.90, 0.80, 0.70, 0.60];

degradationPercentages = [10, 20, 30, 40];

numberOfScenarios = numel(scenarioNames);

%% 4. Define independent noise realizations

numberOfReplicates = 10;

temperatureSeeds = 10001:10010;
feedSeeds = 20001:20010;

%% 5. Store experiment configuration

experiment = struct();

experiment.simulationDuration = simulationDuration;
experiment.driftStartTime = driftStartTime;

experiment.numberOfReplicates = numberOfReplicates;

experiment.scenarioNames = scenarioNames;
experiment.finalActivities = finalActivities;

experiment.degradationPercentages = ...
    degradationPercentages;

experiment.temperatureSeeds = temperatureSeeds;
experiment.feedSeeds = feedSeeds;

experiment.temperatureVariance = 0.04;
experiment.feedVariance = 0.0001;

experiment.samplingInterval = 600;
experiment.reportingDelay = 1200;

experiment.description = ...
    'Repeated catalyst degradation experiments with paired noise seeds.';

%% 6. Initialize result storage

allResults = struct();

summaryRows = cell( ...
    numberOfReplicates * numberOfScenarios, 8);

rowIndex = 0;

fprintf('\n============================================\n');
fprintf('REPEATED CATALYST EXPERIMENTS\n');
fprintf('============================================\n');

fprintf('Replicates: %d\n', numberOfReplicates);
fprintf('Scenarios per replicate: %d\n', numberOfScenarios);
fprintf('Total simulations: %d\n', ...
    numberOfReplicates * numberOfScenarios);

%% 7. Configure simulation

set_param(model, ...
    'StopTime', num2str(simulationDuration), ...
    'SimulationMode', 'normal');

%% 8. Execute repeated experiments

try

    for r = 1:numberOfReplicates

        temperatureSeed = temperatureSeeds(r);
        feedSeed = feedSeeds(r);

        fprintf('\n\n============================================\n');
        fprintf('REPLICATE %02d OF %02d\n', ...
            r, numberOfReplicates);
        fprintf('============================================\n');

        fprintf('Temperature seed: %d\n', temperatureSeed);
        fprintf('Feed seed: %d\n', feedSeed);

        %% 8.1 Set paired noise seeds

        set_param(temperatureBlock, ...
            'Seed', num2str(temperatureSeed));

        set_param(feedBlock, ...
            'Seed', num2str(feedSeed));

        for k = 1:numberOfScenarios

            scenario = scenarioNames{k};

            finalActivity = finalActivities(k);

            rampSlope = (finalActivity - 1) / ...
                (simulationDuration - driftStartTime);

            fprintf('\n--------------------------------------------\n');
            fprintf('Replicate: %02d | Scenario: %s\n', r, scenario);
            fprintf('--------------------------------------------\n');

            %% 8.2 Configure catalyst degradation

            rampBlock = ...
                [model '/CSTR/Catalyst_Activity_Ramp'];

            saturationBlock = ...
                [model '/CSTR/Catalyst_Activity_Limit'];

            set_param(rampBlock, ...
                'slope', num2str(rampSlope, 15));

            set_param(rampBlock, ...
                'start', num2str(driftStartTime));

            set_param(rampBlock, ...
                'InitialOutput', '1');

            set_param(saturationBlock, ...
                'LowerLimit', num2str(finalActivity));

            set_param(saturationBlock, ...
                'UpperLimit', '1');

            %% 8.3 Update model

            clear true_CA true_T measured_T measured_CAf
            clear true_CAf coolant_command catalyst_activity

            set_param(model, 'SimulationCommand', 'update');

            %% 8.4 Execute simulation

            fprintf('Running simulation...\n');

            sim(model);

            fprintf('Simulation completed.\n');

            %% 8.5 Verify logged signals

            requiredSignals = {
                'true_CA'
                'true_T'
                'measured_T'
                'measured_CAf'
                'true_CAf'
                'coolant_command'
                'catalyst_activity'
            };

            for j = 1:numel(requiredSignals)

                assert(exist(requiredSignals{j}, 'var') == 1, ...
                    'Missing signal: %s', requiredSignals{j});

            end

            %% 8.6 Extract simulation data

            drift = struct();

            drift.time = true_CA.Time(:);

            drift.true_CA = squeeze(true_CA.Data);
            drift.true_CA = drift.true_CA(:);

            drift.true_T = squeeze(true_T.Data);
            drift.true_T = drift.true_T(:);

            drift.measured_T = squeeze(measured_T.Data);
            drift.measured_T = drift.measured_T(:);

            drift.measured_CAf = squeeze(measured_CAf.Data);
            drift.measured_CAf = drift.measured_CAf(:);

            drift.true_CAf = squeeze(true_CAf.Data);
            drift.true_CAf = drift.true_CAf(:);

            drift.coolant = squeeze(coolant_command.Data);
            drift.coolant = drift.coolant(:);

            drift.catalyst_activity_time = ...
                catalyst_activity.Time(:);

            drift.catalyst_activity = ...
                squeeze(catalyst_activity.Data);

            drift.catalyst_activity = ...
                drift.catalyst_activity(:);

            %% 8.7 Store experimental metadata

            drift.replicate = r;

            drift.temperatureSeed = temperatureSeed;
            drift.feedSeed = feedSeed;

            drift.scenario = scenario;

            drift.degradation_percent = ...
                degradationPercentages(k);

            drift.initial_activity = 1;
            drift.final_activity = finalActivity;

            drift.ramp_slope = rampSlope;

            drift.drift_start_time = driftStartTime;
            drift.simulation_duration = simulationDuration;

            %% 8.8 Validate simulation output

            assert(numel(drift.time) == numel(drift.true_CA), ...
                'Time and concentration lengths do not match.');

            assert(numel(drift.time) == numel(drift.measured_T), ...
                'Time and temperature lengths do not match.');

            assert(numel(drift.time) == numel(drift.measured_CAf), ...
                'Time and feed concentration lengths do not match.');

            measuredInitialActivity = ...
                drift.catalyst_activity(1);

            measuredFinalActivity = ...
                min(drift.catalyst_activity);

            assert(abs(measuredInitialActivity - 1) < 0.02, ...
                'Incorrect initial catalyst activity.');

            assert(abs(measuredFinalActivity - finalActivity) < 0.02, ...
                'Incorrect final catalyst activity.');

            %% 8.9 Save individual simulation

            runKey = sprintf('R%02d_%s', r, scenario);

            allResults.(runKey) = drift;

            individualFile = fullfile(dataFolder, ...
                [runKey '.mat']);

            save(individualFile, 'drift', '-v7.3');

            %% 8.10 Record summary

            rowIndex = rowIndex + 1;

            summaryRows(rowIndex, :) = {
                r
                string(scenario)
                degradationPercentages(k)
                temperatureSeed
                feedSeed
                numel(drift.time)
                measuredInitialActivity
                measuredFinalActivity
            }';

            fprintf('Samples: %d\n', numel(drift.time));

            fprintf('Initial activity: %.4f\n', ...
                measuredInitialActivity);

            fprintf('Final activity: %.4f\n', ...
                measuredFinalActivity);

            fprintf('Saved: %s\n', individualFile);

        end

    end

catch ME

    fprintf('\nEXPERIMENT FAILED:\n%s\n', ME.message);

    % Restore original model noise and catalyst settings.
    set_param(temperatureBlock, 'Seed', '12345');
    set_param(feedBlock, 'Seed', '54321');

    set_param([model '/CSTR/Catalyst_Activity_Ramp'], ...
        'slope', '-2.77777777777778e-05');

    set_param([model '/CSTR/Catalyst_Activity_Ramp'], ...
        'start', '7200');

    set_param([model '/CSTR/Catalyst_Activity_Limit'], ...
        'LowerLimit', '0.6');

    rethrow(ME);

end

%% 9. Restore original in-memory model configuration

set_param(temperatureBlock, 'Seed', '12345');
set_param(feedBlock, 'Seed', '54321');

set_param([model '/CSTR/Catalyst_Activity_Ramp'], ...
    'slope', '-2.77777777777778e-05');

set_param([model '/CSTR/Catalyst_Activity_Ramp'], ...
    'start', '7200');

set_param([model '/CSTR/Catalyst_Activity_Ramp'], ...
    'InitialOutput', '1');

set_param([model '/CSTR/Catalyst_Activity_Limit'], ...
    'LowerLimit', '0.6');

set_param([model '/CSTR/Catalyst_Activity_Limit'], ...
    'UpperLimit', '1');

%% 10. Create summary table

summary = cell2table(summaryRows, ...
    'VariableNames', {
        'Replicate'
        'Scenario'
        'DegradationPercent'
        'TemperatureSeed'
        'FeedSeed'
        'Samples'
        'InitialActivity'
        'FinalActivity'
    });

%% 11. Save combined results

combinedFile = fullfile(dataFolder, ...
    'CSTR_Repeated_Catalyst_Experiments.mat');

save(combinedFile, ...
    'allResults', 'summary', 'experiment', '-v7.3');

%% 12. Export summary CSV

csvFile = fullfile(dataFolder, ...
    'Repeated_Catalyst_Experiments_Summary.csv');

writetable(summary, csvFile);

%% 13. Final report

fprintf('\n============================================\n');
fprintf('REPEATED EXPERIMENTS COMPLETED\n');
fprintf('============================================\n');

fprintf('Total simulations completed: %d\n', rowIndex);

disp(summary);

fprintf('\nCombined dataset:\n%s\n', combinedFile);

fprintf('\nSummary CSV:\n%s\n', csvFile);

fprintf('\nIndividual datasets:\n%s\n', dataFolder);

fprintf('\n============================================\n');