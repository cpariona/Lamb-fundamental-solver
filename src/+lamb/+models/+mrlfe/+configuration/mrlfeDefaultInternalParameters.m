function mrlfeParams = mrlfeDefaultInternalParameters()
%MRLFEDEFAULTINTERNALPARAMETERS Return internal mRLFE model parameters.

mrlfeParams = struct();
physicalDefaults = lamb.models.mrlfe.mrlfeDefaultParameters();
mrlfeParams.fluidDensity = physicalDefaults.fluidDensity_kgm3;    % [kg/m^3]
mrlfeParams.fluidSoundSpeed = physicalDefaults.fluidSoundSpeed_mps; % [m/s]
mrlfeParams.etaL = 0;                  % [Pa*s]
mrlfeParams.etaS = 0;                  % [Pa*s]
end
