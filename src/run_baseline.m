
%% RUN CORRECTED CSTR BASELINE
% Initialize project and execute six-hour baseline simulation.

clc;

%% 1. Initialize project
run('D:\Projects\softsensor\src\initialize_project.m');

%% 2. Define model name
model = 'Adaptive_CSTR_SoftSensor';
%% 2. Restore validated MPC configuration
nlobj.MV(1).Min = 280;
nlobj.MV(1).Max = 310;

nlobj.MV(1).RateMin = -5;
nlobj.MV(1).RateMax = 5;

nlobj.Weights.ManipulatedVariables = 0;
nlobj.Weights.ManipulatedVariablesRate = 0.1;
nlobj.Weights.OutputVariables = 1;

%% 3. Validate and update model
validateFcns(nlobj, x0, u0(3), u0(1:2)');

set_param(model, 'SimulationCommand', 'update');

%% 4. Run simulation
fprintf('\nRunning six-hour corrected CSTR baseline...\n');

sim(model);

%% 5. Extract simulation signals
baseline.time = true_CA.Time;
baseline.true_CA = true_CA.Data;
baseline.true_T = true_T.Data;
baseline.measured_T = measured_T.Data;
baseline.measured_CAf = measured_CAf.Data;
baseline.true_CAf = true_CAf.Data;
baseline.coolant = coolant_command.Data;

%% 6. Calculate reference
baseline.CA_reference = 8.5698 - ...
    0.0002 .* max(baseline.time - 1, 0);

baseline.CA_reference = min(max(baseline.CA_reference, 2), 10);

%% 7. Calculate tracking metrics
tracking_error = baseline.CA_reference - baseline.true_CA;

baseline.RMSE = sqrt(mean(tracking_error.^2));
baseline.MAE = mean(abs(tracking_error));

%% 8. Save dataset
outputFile = fullfile( ...
    'D:\Projects\softsensor\data', ...
    'CSTR_Corrected_Baseline.mat');

save(outputFile, 'baseline', '-v7.3');

%% 9. Display results
fprintf('\n========== BASELINE RESULTS ==========\n');

fprintf('Samples: %d\n', length(baseline.time));

fprintf('Duration: %.2f hours\n', ...
    (baseline.time(end)-baseline.time(1))/3600);

fprintf('Temperature range: %.3f to %.3f K\n', ...
    min(baseline.true_T), max(baseline.true_T));

fprintf('Concentration range: %.4f to %.4f kmol/m^3\n', ...
    min(baseline.true_CA), max(baseline.true_CA));

fprintf('Coolant range: %.3f to %.3f K\n', ...
    min(baseline.coolant), max(baseline.coolant));

fprintf('Tracking RMSE: %.4f kmol/m^3\n', baseline.RMSE);
fprintf('Tracking MAE: %.4f kmol/m^3\n', baseline.MAE);

fprintf('\nDataset saved to:\n%s\n', outputFile);