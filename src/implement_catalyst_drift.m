%% IMPLEMENT CATALYST ACTIVITY DEGRADATION
clc;

model = 'Adaptive_CSTR_SoftSensor_Drift';
cstr = [model '/CSTR'];

%% 1. Reload clean saved model
if bdIsLoaded(model)
    close_system(model, 0);
end

load_system(model);

%% 2. Get original kinetic output and destinations
kineticBlock = [cstr '/k0 (p4)'];
kineticPorts = get_param(kineticBlock, 'PortHandles');

sourcePort = kineticPorts.Outport(1);
originalLine = get_param(sourcePort, 'Line');

assert(originalLine ~= -1, 'Kinetic output connection missing.');

destinations = get_param(originalLine, 'DstPortHandle');

assert(numel(destinations) == 2, ...
    'Expected two original reaction-rate destinations.');

%% 3. Add Ramp block
add_block('simulink/Sources/Ramp', ...
    [cstr '/Catalyst_Activity_Ramp'], ...
    'slope', '-0.4/14400', ...
    'start', '7200', ...
    'InitialOutput', '1', ...
    'Position', [100 400 220 440]);

%% 4. Add Saturation block
add_block('simulink/Discontinuities/Saturation', ...
    [cstr '/Catalyst_Activity_Limit'], ...
    'UpperLimit', '1', ...
    'LowerLimit', '0.6', ...
    'Position', [280 400 390 440]);

%% 5. Add Product block
add_block('simulink/Math Operations/Product', ...
    [cstr '/Catalyst_Rate_Multiplier'], ...
    'Inputs', '**', ...
    'Position', [430 220 480 270]);

%% 6. Obtain port handles
rampPorts = get_param( ...
    [cstr '/Catalyst_Activity_Ramp'], 'PortHandles');

limitPorts = get_param( ...
    [cstr '/Catalyst_Activity_Limit'], 'PortHandles');

multiplierPorts = get_param( ...
    [cstr '/Catalyst_Rate_Multiplier'], 'PortHandles');

%% 7. Disconnect original kinetic branches
for i = 1:numel(destinations)
    delete_line(cstr, sourcePort, destinations(i));
end

%% 8. Connect catalyst profile
add_line(cstr, rampPorts.Outport(1), ...
    limitPorts.Inport(1), 'autorouting', 'on');

%% 9. Connect kinetic rate and activity to multiplier
add_line(cstr, sourcePort, ...
    multiplierPorts.Inport(1), 'autorouting', 'on');

add_line(cstr, limitPorts.Outport(1), ...
    multiplierPorts.Inport(2), 'autorouting', 'on');

%% 10. Reconnect original destinations
for i = 1:numel(destinations)
    add_line(cstr, multiplierPorts.Outport(1), ...
        destinations(i), 'autorouting', 'on');
end

%% 11. Update and save
set_param(model, 'SimulationCommand', 'update');
save_system(model);

fprintf('\nCATALYST DRIFT IMPLEMENTED SUCCESSFULLY\n');
fprintf('Activity: 1.0 to 0.6 over 6 hours\n');
fprintf('Both kinetic branches connected.\n');