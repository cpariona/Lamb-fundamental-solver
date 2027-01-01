function metadata = mrlfeBuildSurfaceExecutionMetadata(metadata, modelResults, varargin)
%MRLFEBUILDSURFACEEXECUTIONMETADATA Merge surface facts with public solver facts.
%
% modelResults is a cell array with one public result per branch.

p = inputParser;
addParameter(p, 'SurfaceDefault', "Fast", @(x)ischar(x) || isstring(x));
addParameter(p, 'OptimizerProfile', "", @(x)ischar(x) || isstring(x));
addParameter(p, 'GridPolicy', "", @(x)ischar(x) || isstring(x));
parse(p, varargin{:});

qualityAccepted = cellfun(@(r) r.quality.accepted, modelResults);
qualityReasons = cellfun(@(r) r.quality.reason, modelResults);

metadata.supportedExecutionProfiles = guiExecutionProfileValues();
metadata.profileSupportMode = "direct";
metadata.surfaceDefaultExecutionProfile = string(p.Results.SurfaceDefault);
metadata.routePolicy = "lamb.models.mrlfe.mrlfeSolve";
metadata.optimizerProfile = string(p.Results.OptimizerProfile);
metadata.gridPolicy = string(p.Results.GridPolicy);
metadata.qualityAccepted = all(qualityAccepted);
metadata.qualityReason = strjoin(unique(qualityReasons, 'stable'), ", ");
metadata.requestedNumericalPreset = modelResults{1}.execution.requestedPreset;
metadata.effectiveNumericalPreset = modelResults{1}.execution.effectivePreset;
metadata.internalAtlasPreset = ""; % mRLFE has no atlas.
metadata.etaS = modelResults{1}.configuration.effective.parameters.etaS_Pas;
metadata.profileOverrideApplied = false;
metadata.profileOverrideReason = "";
end
