%% SIX-HOUR CSTR CATALYST DRIFT SIMULATION
% Generates the concept-drift dataset for the soft sensor research.

clc;

%% 1. Initialize project and MPC controller
run('D:\Projects\softsensor\src\initialize_project.m');

model = 'Adaptive_CSTR_SoftSensor_Drift';
simulationDuration = 21600;

%% 2. Configure drift model
load_system(model);

% Match the validated baseline MPC manipulated-variable limits
nlobj.MV(1).Min = 280;
nlobj.MV(1).Max = 310;

set_param(model, ...
    'StopTime', num2str(simulationDuration), ...
    'SimulationMode', 'normal');

% Update model before simulation
set_param(model, 'SimulationCommand', 'update');

fprintf('\n========================================\n');
fprintf('STARTING CATALYST DRIFT SIMULATION\n');
fprintf('========================================\n');
fprintf('Model: %s\n', model);
fprintf('Duration: %.2f hours\n', simulationDuration/3600);

%% 3. Run simulation
sim(model);

fprintf('\nSimulation completed.\n');

%% 4. Verify required logged signals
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
    assert(exist(requiredSignals{i}, 'var') == 1, ...
        'Required signal "%s" was not generated.', ...
        requiredSignals{i});
end

%% 5. Extract simulation data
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

drift.catalyst_activity_time = catalyst_activity.Time(:);

drift.catalyst_activity = squeeze(catalyst_activity.Data);
drift.catalyst_activity = drift.catalyst_activity(:);

%% 6. Calculate concentration reference
drift.CA_reference = ...
    8.5698 - 0.0002 .* max(drift.time - 1, 0);

drift.CA_reference = ...
    min(max(drift.CA_reference, 2), 10);

%% 7. Calculate baseline tracking metrics
error_CA = drift.true_CA - drift.CA_reference;

drift.RMSE = sqrt(mean(error_CA.^2));
drift.MAE = mean(abs(error_CA));

%% 8. Save dataset
outputFile = ...
    'D:\Projects\softsensor\data\CSTR_Concept_Drift.mat';

save(outputFile, 'drift', '-v7.3');

%% 9. Display results
fprintf('\n========================================\n');
fprintf('DRIFT SIMULATION RESULTS\n');
fprintf('========================================\n');

fprintf('Samples: %d\n', numel(drift.time));
fprintf('Duration: %.2f hours\n', ...
    (drift.time(end)-drift.time(1))/3600);

fprintf('Temperature range: %.3f to %.3f K\n', ...
    min(drift.true_T), max(drift.true_T));

fprintf('Concentration range: %.4f to %.4f kmol/m^3\n', ...
    min(drift.true_CA), max(drift.true_CA));

fprintf('Catalyst activity range: %.2f to %.2f\n', ...
    min(drift.catalyst_activity), ...
    max(drift.catalyst_activity));

fprintf('Tracking RMSE: %.4f kmol/m^3\n', drift.RMSE);
fprintf('Tracking MAE: %.4f kmol/m^3\n', drift.MAE);

fprintf('\nDataset saved:\n%s\n', outputFile);
fprintf('========================================\n');