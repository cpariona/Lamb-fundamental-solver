function test_model_output_folder_helpers()
%TEST_MODEL_OUTPUT_FOLDER_HELPERS Study runs stay outside the repository and apart.
testRoot = tempname(tempdir);
cleanup = onCleanup(@() removeTestRoot(testRoot)); %#ok<NASGU>

first = resolveStudyOutputFolder(testRoot, 'unit_model', 'case_a');
pause(.01);
second = resolveStudyOutputFolder(testRoot, 'unit_model', 'case_a');
parent = string(fullfile(testRoot, 'unit_model', 'case_a'));
assert(isfolder(first) && isfolder(second) && first ~= second && ...
    fileparts(first) == parent && fileparts(second) == parent, ...
    'Every run must create its own folder under <root>/<model>/<task>.');

repoRoot = testRepositoryRoot(mfilename('fullpath'));
[parentFolder, name, extension] = fileparts(repoRoot);
try
    resolveStudyOutputFolder(parentFolder, [name extension], 'case_a');
    error('test:NotRefused', 'A model folder led back into the repository.');
catch exception
    assert(strcmp(exception.identifier, 'lamb:study:OutputRoot'), exception.message);
end
checkout = string([name extension]);
if ispc, checkout = upper(checkout); end % Letter case does not separate folders there.
for refused = [string(repoRoot), fullfile(repoRoot, "studies"), ...
        fullfile(repoRoot, "..", checkout), "Results"]
    try
        resolveStudyOutputFolder(refused, 'unit_model', 'case_a');
        error('test:NotRefused', 'Output root was accepted: %s', refused);
    catch exception
        assert(strcmp(exception.identifier, 'lamb:study:OutputRoot'), exception.message);
    end
end
% A junction or link outside the checkout may not lead back into it.
% It stays apart from testRoot: a recursive delete could follow it.
link = tempname(tempdir);
if ispc
    status = system(sprintf('mklink /J "%s" "%s" >nul', link, repoRoot));
else
    status = system(sprintf('ln -s "%s" "%s"', repoRoot, link));
end
assert(status == 0, 'Could not create the test link.');
linkCleanup = onCleanup(@() removeLink(link)); %#ok<NASGU>
assert(isInsideRepository(fullfile(link, 'missing', 'run')));
try
    resolveStudyOutputFolder(link, 'unit_model', 'case_a');
    error('test:NotRefused', 'A link led back into the repository.');
catch exception
    assert(strcmp(exception.identifier, 'lamb:study:OutputRoot'), exception.message);
end
% Legitimate destinations: a sibling with a similar name, a missing folder, a
% drive root and a network share.
for accepted = [string(repoRoot) + "-outputs", fullfile(testRoot, "missing", "run"), ...
        string(repoRoot(1:find(repoRoot == filesep, 1))), "\\localhost\missing_share\run"]
    assert(~isInsideRepository(accepted), 'Refused: %s', accepted);
end
fprintf('test_model_output_folder_helpers passed.\n');
end

function removeLink(link)
% Remove the link itself, never its target.
if ispc, system(sprintf('rmdir "%s"', link)); else, delete(link); end
end

function removeTestRoot(testRoot)
if isfolder(testRoot)
    rmdir(testRoot, 's');
end
end
