function comparison = compareOceGroupMeanFits(rayleighLamb,alphaGamma)
% Compare Rayleigh-Lamb and AE alpha-gamma group_mean fits of one case in m/s.
% Each input is a study result or a loaded inversion.mat, with the fields
% ASSEMBLY and NATIVERESULT. Both must use the same original rows, mask, groups,
% thickness and density. Predictions come from the forward solver of each model at
% the measured group frequencies. A model has a valid prediction when its solver
% supports the fitted parameters; AE alpha-gamma native acceptance is separate.
% If one model lacks a valid prediction at any group, neither RMSE is reported.
% The RMSE describes the fit to these means. It is not a model-selection rule.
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
predicted=[rl.Cp_fit_mps nan(size(observed))];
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
    reason="no_valid_prediction: "+strjoin(model(~valid),", ");
end
counts=cellfun(@numel,assembly.groupMap.sourceRows);
sourceRows=vertcat(assembly.groupMap.sourceRows{:});
groupIndex=repelem((1:numel(counts))',counts);
groupIndex=groupIndex(:); % repelem returns a row for one group.
comparison=struct('reduction',"group_mean",'status',status,'reason',reason, ...
    'models',table(model,valid,[NaN;double(ae.accepted)],rmse, ...
        'VariableNames',{'model','predictionValid','nativeAccepted','rmse_mps'}), ...
    'groups',table(frequency,observed,counts,predicted(:,1),predicted(:,2), ...
        'VariableNames',{'frequency_Hz','meanCp_mps','observationCount', ...
        'rayleighLambCp_mps','alphaGammaCp_mps'}), ...
    'repetitions',table(sourceRows,groupIndex, ...
        assembly.experimental.frequency_Hz(sourceRows),assembly.experimental.Cp_mps(sourceRows), ...
        'VariableNames',{'row','groupIndex','frequency_Hz','Cp_mps'}));
end
