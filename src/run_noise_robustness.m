%% SENSOR NOISE ROBUSTNESS EXPERIMENTS
clearvars -except ans;
clc;

fprintf('\n========================================\n');
fprintf('SENSOR NOISE ROBUSTNESS EXPERIMENTS\n');
fprintf('========================================\n');

%% 1. INITIALIZE PROJECT

run('D:\Projects\softsensor\src\initialize_project.m');

model = 'Adaptive_CSTR_SoftSensor_Robustness';

load_system(model);

simulationDuration = 21600;

nlobj.MV(1).Min = 280;
nlobj.MV(1).Max = 310;

set_param(model, 'StopTime', num2str(simulationDuration));

%% 2. IDENTIFY NOISE BLOCKS

noiseBlocks = find_system(model, ...
    'LookUnderMasks', 'all', ...
    'FollowLinks', 'on', ...
    'BlockType', 'RandomNumber');

feedBlock = '';
temperatureBlock = '';

for k = 1:numel(noiseBlocks)

    blockName = strtrim(get_param(noiseBlocks{k}, 'Name'));

    if contains(blockName, 'Feed Concentration_Noise')
        feedBlock = noiseBlocks{k};
    end

    if contains(blockName, 'Temperature_Noise')
        temperatureBlock = noiseBlocks{k};
    end

end

assert(~isempty(feedBlock), ...
    'Feed concentration noise block not found.');

assert(~isempty(temperatureBlock), ...
    'Temperature noise block not found.');

%% 3. DEFINE EXPERIMENTS

conditions = {'Low', 'Normal', 'High'};

temperatureVariance = [0.01, 0.04, 0.16];

feedVariance = [0.000025, 0.0001, 0.0004];

robustness = struct();

%% 4. RUN EXPERIMENTS

for k = 1:numel(conditions)

    condition = conditions{k};

    fprintf('\n----------------------------------------\n');
    fprintf('Running %s Noise Experiment\n', condition);
    fprintf('----------------------------------------\n');

    % Apply noise variances
    set_param(temperatureBlock, ...
        'Variance', num2str(temperatureVariance(k)));

    set_param(feedBlock, ...
        'Variance', num2str(feedVariance(k)));

    % Clear previous simulation outputs
    clear true_CA true_T true_CAf
    clear measured_T measured_CAf
    clear coolant_command catalyst_activity

    % Update model
    set_param(model, 'SimulationCommand', 'update');

    % Run simulation
    sim(model);

    % Verify simulation outputs
    requiredVariables = {
        'true_CA'
        'true_T'
        'measured_T'
        'measured_CAf'
        'true_CAf'
        'coolant_command'
        'catalyst_activity'
    };

    for j = 1:numel(requiredVariables)

        assert(exist(requiredVariables{j}, 'var') == 1, ...
            'Missing simulation output: %s', ...
            requiredVariables{j});

    end

    % Extract timeseries
    robustness.(condition).time = true_CA.Time(:);

    robustness.(condition).true_CA = true_CA.Data(:);

    robustness.(condition).true_T = true_T.Data(:);

    robustness.(condition).measured_T = measured_T.Data(:);

    robustness.(condition).measured_CAf = measured_CAf.Data(:);

    robustness.(condition).true_CAf = true_CAf.Data(:);

    robustness.(condition).coolant = coolant_command.Data(:);

    robustness.(condition).catalyst_activity = ...
        catalyst_activity.Data(:);

    % Save experiment configuration
    robustness.(condition).temperature_variance = ...
        temperatureVariance(k);

    robustness.(condition).feed_variance = ...
        feedVariance(k);

    robustness.(condition).temperature_seed = 12345;

    robustness.(condition).feed_seed = 54321;

    fprintf('Samples: %d\n', ...
        numel(robustness.(condition).time));

    fprintf('Temperature variance: %.6f\n', ...
        temperatureVariance(k));

    fprintf('Feed variance: %.6f\n', ...
        feedVariance(k));

    fprintf('Simulation completed successfully.\n');

end

%% 5. SAVE RESULTS

outputFile = ...
    'D:\Projects\softsensor\data\CSTR_Noise_Robustness.mat';

save(outputFile, 'robustness', ...
    'conditions', ...
    'temperatureVariance', ...
    'feedVariance', '-v7.3');

%% 6. SUMMARY

fprintf('\n========================================\n');
fprintf('ROBUSTNESS EXPERIMENTS COMPLETED\n');
fprintf('========================================\n');

for k = 1:numel(conditions)

    condition = conditions{k};

    fprintf('%s noise: %d samples\n', ...
        condition, ...
        numel(robustness.(condition).time));

end

fprintf('\nResults saved to:\n%s\n', outputFile);