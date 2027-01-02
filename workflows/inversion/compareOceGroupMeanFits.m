function comparison = compareOceGroupMeanFits(rayleighLamb,alphaGamma)
% Compare Rayleigh-Lamb and AE alpha-gamma group_mean fits of one case in m/s.
% Each input is a study result or a loaded inversion.mat, with the fields
% ASSEMBLY and NATIVERESULT. Both must use the same original rows, mask, groups,
% thickness and density. Predictions are evaluated here with the forward solver of
% each model at the measured group frequencies. Rayleigh-Lamb needs a converged
% optimum inside its bounds, and AE alpha-gamma parameters that its solver supports.
% AE alpha-gamma native acceptance is separate.
% If one model lacks a valid prediction at any group, neither RMSE is reported.
% The RMSE describes the fit to these means. It is not a model-selection rule.
% SAMPLEDFORDISPLAY marks the rows and groups to draw: all in QH, and in Pulse the
% GRAPHICSAMPLINGMAPPING of the Rayleigh-Lamb input. No metric or prediction uses it.
rl=rayleighLamb.nativeResult;
ae=alphaGamma.nativeResult;
assembly=rayleighLamb.assembly;
assert(isfield(assembly,'groupMap') && isfield(alphaGamma.assembly,'groupMap'), ...
    'lamb:study:ComparisonReduction','Compare fits with reduction = "group_mean" only.');
assert(isequal(rl.modelFamily,"rayleigh_lamb") && isequal(rl.branchName,"A0") && ...
    isequal(ae.model,"acoustoelastic_prestressed_plate"), ...
    'lamb:study:ComparisonFamily','Supply a Rayleigh-Lamb A0 fit and an AE alpha-gamma fit.');
assert(isequaln(assembly,alphaGamma.assembly) && ...
    isequal(rl.frequency_Hz,ae.experimental.frequency_Hz) && ...
    isequal(rl.Cp_exp_mps,ae.experimental.Cp_mps) && ...
    rl.allParams.thickness==ae.physical.thickness_m && ...
    rl.allParams.rho==ae.physical.density_kgpm3, ...
    'lamb:study:ComparisonMismatch', ...
    'Both fits require the same original rows, mask, means, thickness and density.');

frequency=rl.frequency_Hz;
observed=rl.Cp_exp_mps;
predicted=nan(numel(observed),2);
if isRegularRlOptimum(rl)
    predicted(:,1)=lamb.fitting.rayleigh_lamb.rlEvaluateFitModel(rl.allParams,frequency, ...
        rl.branchName,rl.problem.solverOptions);
end
if ae.diagnostics.physicalCandidate
    physical=ae.physical;
    physical.alpha_Pa=ae.alpha_Pa;
    physical.gamma_Pa=ae.gamma_Pa;
    forward=lamb.models.acoustoelastic_alpha_gamma.aeAlphaGammaSolveDispersion(frequency,physical);
    predicted(:,2)=forward.phaseVelocity_mps;
end
model=["RayleighLamb";"AEAlphaGamma"];
valid=all(isfinite(predicted),1)';
rmse=nan(2,1);
status="available";reason="";
if all(valid)
    rmse=sqrt(mean((predicted-observed).^2,1))';
else
    status="unavailable";
    cause=["no_valid_prediction";"no_valid_prediction"];
    if ~isRegularRlOptimum(rl),cause(1)="inadmissible_optimum";end
    reason=strjoin(cause(~valid)+": "+model(~valid),"; ");
end
counts=cellfun(@numel,assembly.groupMap.sourceRows);
sourceRows=vertcat(assembly.groupMap.sourceRows{:});
groupIndex=repelem((1:numel(counts))',counts);
groupIndex=groupIndex(:); % repelem returns a row for one group.
sampled=true(numel(assembly.experimental.frequency_Hz),1);
if ~isfield(assembly,'physicalFrequency_Hz') % Pulse
    sampled(:)=false;
    mapping=rayleighLamb.graphicSamplingMapping;
    if ~isempty(mapping)
        sampled=oceInversionGraphicRows(assembly.lineage,mapping,numel(sampled));
    end
end
sampledGroups=cellfun(@(rows) any(sampled(rows)),assembly.groupMap.sourceRows);
comparison=struct('reduction',"group_mean",'status',status,'reason',reason, ...
    'models',table(model,[numel(rl.freeParams);2],valid,[NaN;double(ae.accepted)],rmse, ...
        'VariableNames',{'model','parameterCount','predictionValid','nativeAccepted','rmse_mps'}), ...
    'groups',table(frequency,observed,counts,predicted(:,1),predicted(:,2),sampledGroups, ...
        'VariableNames',{'frequency_Hz','meanCp_mps','observationCount', ...
        'rayleighLambCp_mps','alphaGammaCp_mps','sampledForDisplay'}), ...
    'repetitions',table(sourceRows,groupIndex, ...
        assembly.experimental.frequency_Hz(sourceRows),assembly.experimental.Cp_mps(sourceRows), ...
        sampled(sourceRows), ...
        'VariableNames',{'row','groupIndex','frequency_Hz','Cp_mps','sampledForDisplay'}));
end
