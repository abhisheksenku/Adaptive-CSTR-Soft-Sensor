%% CATALYST DEGRADATION-RATE SENSITIVITY EXPERIMENT
% Research:
% Adaptive Machine Learning-Based Soft Sensor for Nonlinear CSTRs
% Under Concept Drift and Delayed Laboratory Measurements
%
% Four catalyst degradation scenarios:
% D1: 10% degradation
% D2: 20% degradation
% D3: 30% degradation
% D4: 40% degradation (existing reference case)
%
% Fixed simulation duration: 21600 seconds (6 hours)
% Fixed degradation start: 7200 seconds (2 hours)

clc;

%% 1. Initialize project

run('D:\Projects\softsensor\src\initialize_project.m');

model = 'Adaptive_CSTR_SoftSensor_Drift';

modelPath = ...
    'D:\Projects\softsensor\simulink\Adaptive_CSTR_SoftSensor_Drift.slx';

dataFolder = 'D:\Projects\softsensor\data';

simulationDuration = 21600;
driftStartTime = 7200;

load_system(modelPath);

% Match validated MPC settings
nlobj.MV(1).Min = 280;
nlobj.MV(1).Max = 310;

%% 2. Define degradation scenarios

scenarioNames = {'D1_Mild','D2_Moderate','D3_Severe','D4_Existing'};

finalActivities = [0.90, 0.80, 0.70, 0.60];

degradationPercentages = [10, 20, 30, 40];

numberOfScenarios = numel(scenarioNames);

% Store all results
scenarioData = struct();

summary = table( ...
    'Size',[numberOfScenarios 7], ...
    'VariableTypes', ...
    {'string','double','double','double','double','double','double'}, ...
    'VariableNames', ...
    {'Scenario','DegradationPercent','FinalActivity', ...
     'Samples','Temperature_RMSE','Concentration_RMSE', ...
     'Concentration_MAE'});

fprintf('\n============================================\n');
fprintf('CATALYST DEGRADATION SENSITIVITY EXPERIMENT\n');
fprintf('============================================\n');

fprintf('Simulation duration: %.2f hours\n', ...
    simulationDuration/3600);

fprintf('Drift starts at: %.2f hours\n', ...
    driftStartTime/3600);

%% 3. Execute all four scenarios

for k = 1:numberOfScenarios

    scenario = scenarioNames{k};

    finalActivity = finalActivities(k);

    degradation = degradationPercentages(k)/100;

    rampSlope = (finalActivity - 1)/ ...
        (simulationDuration - driftStartTime);

    fprintf('\n--------------------------------------------\n');
    fprintf('Running scenario: %s\n',scenario);
    fprintf('--------------------------------------------\n');

    fprintf('Degradation: %.0f%%\n', ...
        degradationPercentages(k));

    fprintf('Initial activity: 1.00\n');
    fprintf('Final activity: %.2f\n',finalActivity);

    fprintf('Ramp slope: %.10f\n',rampSlope);

    %% 3.1 Configure catalyst degradation

    rampBlock = [model '/CSTR/Catalyst_Activity_Ramp'];

    saturationBlock = ...
        [model '/CSTR/Catalyst_Activity_Limit'];

    set_param(rampBlock, ...
        'slope',num2str(rampSlope,15));

    set_param(rampBlock, ...
        'start',num2str(driftStartTime));

    set_param(rampBlock, ...
        'InitialOutput','1');

    set_param(saturationBlock, ...
        'LowerLimit',num2str(finalActivity));

    set_param(saturationBlock, ...
        'UpperLimit','1');

    %% 3.2 Configure simulation

    set_param(model, ...
        'StopTime',num2str(simulationDuration), ...
        'SimulationMode','normal');

    % Remove previous simulation signals
    clear true_CA true_T measured_T measured_CAf
    clear true_CAf coolant_command catalyst_activity

    % Update model
    set_param(model,'SimulationCommand','update');

    %% 3.3 Run simulation

    fprintf('\nStarting six-hour simulation...\n');

    sim(model);

    fprintf('Simulation completed.\n');

    %% 3.4 Verify logged signals

    requiredSignals = {
        'true_CA'
        'true_T'
        'measured_T'
        'measured_CAf'
        'true_CAf'
        'coolant_command'
        'catalyst_activity'
    };

    for i = 1:numel(requiredSignals)

        assert(exist(requiredSignals{i},'var') == 1, ...
            'Missing simulation signal: %s', ...
            requiredSignals{i});

    end

    %% 3.5 Extract simulation data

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

    %% 3.6 Store experimental configuration

    drift.scenario = scenario;

    drift.degradation_percent = ...
        degradationPercentages(k);

    drift.initial_activity = 1;

    drift.final_activity = finalActivity;

    drift.ramp_slope = rampSlope;

    drift.drift_start_time = driftStartTime;

    drift.simulation_duration = simulationDuration;

    %% 3.7 Calculate concentration reference

    drift.CA_reference = ...
        8.5698 - 0.0002 .* max(drift.time - 1,0);

    drift.CA_reference = ...
        min(max(drift.CA_reference,2),10);

    %% 3.8 Calculate tracking metrics

    error_CA = drift.true_CA - drift.CA_reference;

    drift.RMSE = sqrt(mean(error_CA.^2));

    drift.MAE = mean(abs(error_CA));

    error_T = drift.true_T - 311.2639;

    drift.temperature_RMSE = ...
        sqrt(mean(error_T.^2));

    %% 3.9 Verify catalyst activity

    measuredInitialActivity = drift.catalyst_activity(1);

    measuredFinalActivity = ...
        min(drift.catalyst_activity);

    fprintf('\nScenario results:\n');

    fprintf('Samples: %d\n',numel(drift.time));

    fprintf('Measured initial activity: %.4f\n', ...
        measuredInitialActivity);

    fprintf('Measured minimum activity: %.4f\n', ...
        measuredFinalActivity);

    fprintf('Concentration range: %.4f to %.4f\n', ...
        min(drift.true_CA),max(drift.true_CA));

    fprintf('Tracking RMSE: %.4f\n',drift.RMSE);

    fprintf('Tracking MAE: %.4f\n',drift.MAE);

    % Verify intended degradation profile
    assert(abs(measuredInitialActivity - 1) < 0.02, ...
        'Unexpected initial catalyst activity in %s.',scenario);

    assert(abs(measuredFinalActivity - finalActivity) < 0.02, ...
        'Unexpected final catalyst activity in %s.',scenario);

    %% 3.10 Save individual dataset

    scenarioData.(scenario) = drift;

    outputFile = fullfile(dataFolder, ...
        ['CSTR_Catalyst_' scenario '.mat']);

    save(outputFile,'drift','-v7.3');

    fprintf('\nSaved: %s\n',outputFile);

    %% 3.11 Update summary

    summary.Scenario(k) = string(scenario);

    summary.DegradationPercent(k) = ...
        degradationPercentages(k);

    summary.FinalActivity(k) = finalActivity;

    summary.Samples(k) = numel(drift.time);

    summary.Temperature_RMSE(k) = ...
        drift.temperature_RMSE;

    summary.Concentration_RMSE(k) = drift.RMSE;

    summary.Concentration_MAE(k) = drift.MAE;

end

%% 4. Save combined results

combinedFile = fullfile(dataFolder, ...
    'CSTR_Catalyst_Sensitivity.mat');

save(combinedFile, ...
    'scenarioData','summary','finalActivities', ...
    'degradationPercentages','simulationDuration', ...
    'driftStartTime','-v7.3');

%% 5. Export summary CSV

csvFile = fullfile(dataFolder, ...
    'Catalyst_Sensitivity_Summary.csv');

writetable(summary,csvFile);

%% 6. Display final comparison

fprintf('\n============================================\n');
fprintf('CATALYST SENSITIVITY EXPERIMENT COMPLETED\n');
fprintf('============================================\n');

disp(summary);

fprintf('\nCombined MAT file:\n%s\n',combinedFile);

fprintf('\nSummary CSV:\n%s\n',csvFile);

fprintf('\nAll four scenarios completed successfully.\n');
fprintf('============================================\n');