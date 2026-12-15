function test_repository_dependency_boundaries_contract()
%TEST_REPOSITORY_DEPENDENCY_BOUNDARIES_CONTRACT Guard source-layer direction.

repoRoot = testRepositoryRoot(mfilename('fullpath'));
paths = gitMatlab(repoRoot);

assertLayer(repoRoot, paths, "src/+lamb/+models/", ...
    ["src/+lamb/+fitting/", "integrations/", "visualization/", "studies/", "app/", "examples/", "tests/"]);
assertLayer(repoRoot, paths, "src/+lamb/+fitting/", ...
    ["integrations/", "visualization/", "studies/", "app/", "examples/", "tests/"]);
assertLayer(repoRoot, paths, "src/+lamb/+elasticity/", ...
    ["src/+lamb/+fitting/", "integrations/", "visualization/", "studies/", "app/", "examples/", "tests/"]);
assertLayer(repoRoot, paths, "src/+lamb/+grids/", ...
    ["src/+lamb/+fitting/", "integrations/", "visualization/", "studies/", "app/", "examples/", "tests/"]);
assertLayer(repoRoot, paths, "src/+lamb/+sweeps/", ...
    ["src/+lamb/+models/", "src/+lamb/+fitting/", "integrations/", "visualization/", "studies/", "app/", "examples/", "tests/"]);
assertLayer(repoRoot, paths, "integrations/", ["visualization/", "app/", "studies/", "examples/", "tests/"]);
assertLayer(repoRoot, paths, "visualization/", ["src/+lamb/+fitting/", "integrations/", "app/", "studies/", "examples/", "tests/"]);
assertLayer(repoRoot, paths, "studies/", ["app/", "examples/", "tests/"]);
assertLayer(repoRoot, paths, "app/", ["studies/", "examples/", "tests/"]);
assertLayer(repoRoot, paths, "examples/", ["studies/", "app/", "workflows/", "tests/"]);
assertLayer(repoRoot, paths, "workflows/", ["app/", "studies/", "examples/", "tests/"]);
% Human workflows may consume production APIs; production never consumes drivers.
workflowNames = matlabNames(paths(startsWith(paths,"workflows/") & endsWith(paths,".m")));
productionPaths = paths(startsWith(paths, ...
    ["src/", "integrations/", "visualization/", "app/", "studies/"]) & endsWith(paths,".m"));
assertNoCalls(repoRoot, productionPaths, workflowNames, ...
    'Production, GUI, and studies must not call human workflow implementations');
for path = paths(startsWith(paths,["src/","visualization/"])).'
    executable = executableMatlabText(fileread(fullfile(repoRoot,path)));
    assert(isempty(regexp(executable,'(?<![A-Za-z0-9_.])oce\.', 'once')), ...
        'Science and visualization must not depend on the external OCE package: %s',path);
end
% Enforce the operation's dependencies, without fixing its directory.
integrationPaths = paths(endsWith(paths, "/prepareOceFitObservations.m"));
assert(isscalar(integrationPaths), 'Observation preparation must resolve to one maintained API.');
fittingNames = matlabNames(paths(startsWith(paths, "src/+lamb/+fitting/")));
modelNames = matlabNames(paths(startsWith(paths, "src/+lamb/+models/")));
visualizationPaths = paths(startsWith(paths,"visualization/") & endsWith(paths,".m"));
assertNoCalls(repoRoot, visualizationPaths, ...
    [fittingNames; "load"; "readtable"; "prepareOceFitObservations"; ...
    "prepareOceQhFitObservations"; "assertOceDirectionCompatibility"; "FitTool_GUI"; "LambFundamental_GUI"], ...
    'Inverse visualization consumes native results; it must not fit, import or initialize a GUI');
assertNoCalls(repoRoot, integrationPaths, ...
    [fittingNames; modelNames; ...
    "guiReadExperimentalFitFile"; "guiPrepareExperimentalFitData"; "load"; "save"; "readtable"], ...
    'OCE observation preparation must not own fitting, physics, GUI import or schema I/O');
assertMaintainedModelFamilies(paths);
assertCrossFamilyModelDependencies(repoRoot, paths);
assertNeutralOwnership(repoRoot);
assertAeInternalBoundaries(repoRoot, paths);

fprintf('Repository dependency-boundary contract test passed.\n');
end

function assertMaintainedModelFamilies(paths)
modelPaths = paths(startsWith(paths, "src/+lamb/+models/"));
tokens = regexp(cellstr(modelPaths), ...
    '^src/\+lamb/\+models/\+([^/]+)/', 'tokens', 'once');
tokens = tokens(~cellfun(@isempty, tokens));
actual = unique(string(cellfun(@(token)token{1}, tokens, 'UniformOutput', false)));
expected = ["acoustoelastic_iop_hgo"; "acoustoelastic_prestressed_plate"; "mrlfe"; "rayleigh_lamb"];
assert(isequal(sort(actual(:)), sort(expected(:))), ...
    'Maintained model-family surface changed: %s', ...
    strjoin(setxor(actual, expected), ', '));
end

function assertCrossFamilyModelDependencies(repoRoot, paths)
families = ["rayleigh_lamb"; "mrlfe"; "acoustoelastic_iop_hgo"; "acoustoelastic_prestressed_plate"];
allowedSource = "src/+lamb/+models/+mrlfe/+tracking/mrlfeBuildSeed.m";
allowedTargets = ["rlDefaultOptions"; "rlComputeFundamentalLambModes"];
requiredSeedTarget = "rlComputeFundamentalLambModes";
seedRouteFound = false;

for sourceIndex = 1:numel(families)
    sourceFamily = families(sourceIndex);
    sourcePrefix = "src/+lamb/+models/+" + sourceFamily + "/";
    sourcePaths = paths(startsWith(paths, sourcePrefix) & endsWith(paths, ".m"));
    assert(~isempty(sourcePaths), ...
        'Cross-family scan source is empty for model family %s.', sourceFamily);

    for targetIndex = 1:numel(families)
        targetFamily = families(targetIndex);
        if targetFamily == sourceFamily
            continue;
        end
        targetPrefix = "src/+lamb/+models/+" + targetFamily + "/";
        targetNames = matlabNames(paths(startsWith(paths, targetPrefix) & endsWith(paths, ".m")));
        assert(~isempty(targetNames), ...
            'Cross-family scan target is empty for model family %s.', targetFamily);

        for path = sourcePaths(:).'
            source = fileread(fullfile(repoRoot, path));
            offenders = intersect(matlabCallNames(source), targetNames);
            if path == allowedSource && sourceFamily == "mrlfe" && ...
                    targetFamily == "rayleigh_lamb"
                unexpected = setdiff(offenders, allowedTargets);
                assert(isempty(unexpected), ...
                    'Authorized mRLFE seed owner calls unexpected Rayleigh-Lamb APIs: %s', ...
                    strjoin(unexpected, ', '));
                seedRouteFound = seedRouteFound || ismember(requiredSeedTarget, offenders);
            else
                assert(isempty(offenders), ...
                    'Cross-family dependency %s -> %s is forbidden in %s through: %s', ...
                    sourceFamily, targetFamily, path, strjoin(offenders, ', '));
            end
        end
    end
end

assert(seedRouteFound, ...
    'The authorized mRLFE -> Rayleigh-Lamb seed route is missing from %s.', allowedSource);
end

function assertNeutralOwnership(repoRoot)
assertCanonicalOwner(repoRoot, 'lamb.grids.buildFrequencyVector', ...
    'src/+lamb/+grids/buildFrequencyVector.m');
assertCanonicalOwner(repoRoot, 'lamb.elasticity.elasticFromLame', ...
    'src/+lamb/+elasticity/elasticFromLame.m');
assertCanonicalOwner(repoRoot, 'lamb.elasticity.elasticFromMuNu', ...
    'src/+lamb/+elasticity/elasticFromMuNu.m');
assert(isempty(which('rlBuildFrequencyVector')), ...
    'The retired Rayleigh-Lamb frequency wrapper must not remain discoverable.');
end

function assertCanonicalOwner(repoRoot, functionName, relativePath)
expected = string(fullfile(repoRoot, replace(string(relativePath), "/", filesep)));
resolved = string(which(functionName, '-all'));
assert(isscalar(resolved) && resolved == expected, ...
    'Unexpected owner for %s. Expected %s, got %s.', ...
    functionName, expected, strjoin(resolved, ', '));
end

function assertAeInternalBoundaries(repoRoot, paths)
directDiagnosticNames = ["aeSolveDispersion"; "aeSolveIOPHGODispersion"];
for name = directDiagnosticNames.'
    assertCanonicalOwner(repoRoot, ...
        "lamb.models.acoustoelastic_iop_hgo.diagnostics." + name, ...
        "src/+lamb/+models/+acoustoelastic_iop_hgo/+diagnostics/" + name + ".m");
end
productionInternalNames = [ ...
    "aeFindAtlasLocalMinima"; "aeLinkAtlasBranches"; "aeSplitAtlasBranches"; ...
    "aeSelectAtlasA0Branch"; "aeApplyAtlasA0FallbackPolicy"];
assertQualifiedCallIsDetected(productionInternalNames);
workflowPaths = paths( ...
    startsWith(paths, ["app/", "integrations/", "visualization/", "examples/"]) | ...
    startsWith(paths, [ ...
        "src/+lamb/+fitting/+acoustoelastic_iop_hgo/", ...
        "studies/sensitivity/acoustoelastic_iop_hgo/"]));
assertNoCalls(repoRoot, workflowPaths, productionInternalNames, ...
    'App, workflow, and example code calls AE tracking or policy internals');
productionModelPaths = paths(startsWith(paths, ...
    "src/+lamb/+models/+acoustoelastic_iop_hgo/") & ...
    ~startsWith(paths, "src/+lamb/+models/+acoustoelastic_iop_hgo/+diagnostics/"));
assertNoCalls(repoRoot, [productionModelPaths; workflowPaths], directDiagnosticNames, ...
    'Official model and workflow routes call direct AE diagnostic solves');

diagnosticStudyPaths = paths(startsWith(paths, ...
    "studies/solver_diagnostics/acoustoelastic_iop_hgo/") & endsWith(paths, ".m"));
assert(~isempty(diagnosticStudyPaths), 'AE solver-diagnostic scan must not be empty.');
diagnosticStudyNames = matlabNames(diagnosticStudyPaths);
solverPaths = paths(startsWith(paths, ...
    "src/+lamb/+models/+acoustoelastic_iop_hgo/+solvers/") & endsWith(paths, ".m"));
assertNoCalls(repoRoot, solverPaths, diagnosticStudyNames, ...
    'AE solver calls a study-layer diagnostic');

modelDiagnosticPaths = paths(startsWith(paths, ...
    "src/+lamb/+models/+acoustoelastic_iop_hgo/+diagnostics/") & endsWith(paths, ".m"));
assertNoCalls(repoRoot, modelDiagnosticPaths, productionInternalNames, ...
    'AE model diagnostic owns production tracking or branch policy');
end

function assertNoCalls(repoRoot, sourcePaths, forbiddenNames, message)
for i = 1:numel(sourcePaths)
    source = fileread(fullfile(repoRoot, sourcePaths(i)));
    offenders = intersect(matlabCallNames(source), forbiddenNames);
    assert(isempty(offenders), '%s through %s: %s', ...
        message, sourcePaths(i), strjoin(offenders, ', '));
end
end

function assertQualifiedCallIsDetected(forbiddenNames)
qualifiedCall = [ ...
    'lamb.models.acoustoelastic_iop_hgo.tracking.' ...
    'aeFindAtlasLocalMinima(atlas);'];
offenders = intersect(matlabCallNames(qualifiedCall), forbiddenNames);
assert(ismember("aeFindAtlasLocalMinima", offenders), ...
    'Qualified forbidden AE calls must be reduced to their bare semantic name.');
end

function assertLayer(repoRoot, paths, sourcePrefix, forbiddenPrefixes)
sourcePaths = paths(startsWith(paths, sourcePrefix));
assert(~isempty(sourcePaths), 'Dependency scan source is empty: %s', sourcePrefix);
forbiddenPaths = paths(startsWith(paths, forbiddenPrefixes));
forbiddenNames = matlabNames(forbiddenPaths);

for i = 1:numel(sourcePaths)
    source = fileread(fullfile(repoRoot, sourcePaths(i)));
    offenders = intersect(matlabCallNames(source), forbiddenNames);
    assert(isempty(offenders), '%s depends on a forbidden layer through: %s', ...
        sourcePaths(i), strjoin(offenders, ', '));
end
end

function names = matlabCallNames(source)
executable = executableMatlabText(source);
callTokens = regexp(executable, ...
    '(?<![A-Za-z0-9_])([A-Za-z]\w*)\s*\(', 'tokens');
if isempty(callTokens)
    callTokens = strings(0, 1);
else
    callTokens = string([callTokens{:}]);
end
dynamicTokens = regexp(source, ...
    '(?:feval|str2func)\s*\(\s*[''"](?:[A-Za-z]\w*\.)*([A-Za-z]\w*)[''"]', ...
    'tokens');
if isempty(dynamicTokens)
    dynamicTokens = strings(0, 1);
else
    dynamicTokens = string([dynamicTokens{:}]);
end
names = unique([callTokens(:); dynamicTokens(:)]);
end

function names = matlabNames(paths)
names = strings(numel(paths), 1);
for i = 1:numel(paths)
    [~, name] = fileparts(paths(i));
    names(i) = string(name);
end
names = unique(names);
end

function paths = gitMatlab(repoRoot)
[status, output] = system(sprintf('git -C "%s" ls-files --cached --others --exclude-standard "*.m"', repoRoot));
assert(status == 0, 'Could not enumerate tracked MATLAB files.');
paths = replace(splitlines(string(strtrim(output))), "\", "/");
paths(paths == "") = [];
paths = unique(paths,'stable');
paths = paths(arrayfun(@(p)isfile(fullfile(repoRoot,p)),paths));
end

function text = executableMatlabText(text)
text = regexprep(text, '%\{[\s\S]*?%\}', ' ');
text = regexprep(text, '''(?:[^'']|'''')*''', '''''');
text = regexprep(text, '"(?:[^"]|"")*"', '""');
text = regexprep(text, '%[^\r\n]*', ' ');
end
