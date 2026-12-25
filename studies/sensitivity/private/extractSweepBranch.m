function branch = extractSweepBranch(result, modelName, branchName)
%EXTRACTSWEEPBRANCH Return the solved branch of one sweep result, or [].

branch = [];
if modelName == "RayleighLamb"
    if isfield(result, 'modes') && isfield(result.modes, char(branchName))
        branch = result.modes.(char(branchName));
    end
    return;
end

if isfield(result, 'model') && string(result.model) == "mrlfe" && ...
        string(result.branch) == branchName
    branch = result;
    return;
end

if isfield(result, 'model') && string(result.model) == "acoustoelastic_iop_hgo" && ...
        string(result.branch) == branchName
    branch = result;
end
end
