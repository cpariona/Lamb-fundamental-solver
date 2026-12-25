function branchOut = mrlfeApplyTerminationPolicy(branchIn, seed, configuration)
%MRLFEAPPLYTERMINATIONPOLICY Apply the requested mRLFE branch termination policy.

policy = string(configuration.terminationPolicy);
branchOut = branchIn;
branchOut.terminationPolicy = policy;

switch policy
    case "physicalTail"
        if configuration.branch == "A0Like"
            branchOut = lamb.models.mrlfe.policies.mrlfeEvaluatePhysicalTail(branchOut, seed.Cp, seed.frequency);
        end
    case "none"
        return;
    case "continuity"
        return;
    otherwise
        error('mrlfe:InvalidTerminationPolicy', ...
            'Unsupported mRLFE termination policy "%s".', policy);
end
end
