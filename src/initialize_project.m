%% ADAPTIVE CSTR SOFT SENSOR - PROJECT INITIALIZATION
% MATLAB R2025b

clc;

fprintf('\n============================================\n');
fprintf(' ADAPTIVE CSTR SOFT SENSOR INITIALIZATION\n');
fprintf('============================================\n');

%% 1. PROJECT PATHS

projectRoot = 'D:\Projects\softsensor';

srcDir = fullfile(projectRoot, 'src');
simulinkDir = fullfile(projectRoot, 'simulink');

dataDir = fullfile(projectRoot, 'data');
figureDir = fullfile(projectRoot, 'results', 'figures');
metricsDir = fullfile(projectRoot, 'results', 'metrics');

addpath(genpath(srcDir));
addpath(genpath(simulinkDir));

%% 2. MODEL CONFIGURATION

modelName = 'Adaptive_CSTR_SoftSensor';

modelFile = fullfile(simulinkDir, ...
    'Adaptive_CSTR_SoftSensor.slx');

assert(isfile(modelFile), ...
    'Research Simulink model was not found.');

%% 3. LOAD SIMULINK MODEL

if ~bdIsLoaded(modelName)
    fprintf('\nLoading Simulink model...\n');
    load_system(modelFile);
end

%% 4. SIMULATION CONFIGURATION

Ts = 0.5;
simulationDuration = 21600;

set_param(modelName, ...
    'StopTime', num2str(simulationDuration));

%% 5. INITIAL CSTR STATE

x0 = [311.2639; 8.5698; 0];

%% 6. NONLINEAR MPC CONFIGURATION

nlobj = nlmpc(3, 1, 'MV', 3, 'MD', [1 2], 'UD', 4);

nlobj.Ts = Ts;

nlobj.PredictionHorizon = 6;
nlobj.ControlHorizon = [2 2 2];

nlobj.MV(1).ScaleFactor = 300;
nlobj.MV(1).RateMin = -5;
nlobj.MV(1).RateMax = 5;

nlobj.States(1).ScaleFactor = 300;
nlobj.States(2).ScaleFactor = 10;

nlobj.Model.StateFcn = 'exocstrStateFcnCT';
nlobj.Model.OutputFcn = 'exocstrOutputFcn';

u0 = [10; 298.15; 298.15];

%% 7. VALIDATE MPC CONFIGURATION

validateFcns(nlobj, x0, u0(3), u0(1:2)');

%% 8. UPDATE SIMULINK MODEL

fprintf('\nUpdating Simulink model...\n');

set_param(modelName, 'SimulationCommand', 'update');

fprintf('Simulink model updated successfully.\n');

%% 9. INITIALIZATION SUMMARY

fprintf('\nProject root: %s\n', projectRoot);
fprintf('Model: %s\n', modelName);
fprintf('Sample time: %.2f seconds\n', Ts);
fprintf('Simulation duration: %.0f seconds\n', simulationDuration);
fprintf('Initial reactor temperature: %.4f K\n', x0(1));
fprintf('Initial reactor concentration: %.4f kmol/m^3\n', x0(2));

fprintf('\nMPC validation successful.\n');
fprintf('Project initialization completed.\n');
fprintf('============================================\n');