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
[parentFolder, name] = fileparts(repoRoot);
try
    resolveStudyOutputFolder(parentFolder, name, 'case_a');
    error('test:NotRefused', 'A model folder led back into the repository.');
catch exception
    assert(strcmp(exception.identifier, 'lamb:study:OutputRoot'), exception.message);
end
for refused = [string(repoRoot), fullfile(repoRoot, "studies"), ...
        fullfile(repoRoot, "..", upper(extractAfter(repoRoot, fileparts(repoRoot) + string(filesep)))), "Results"]
    try
        resolveStudyOutputFolder(refused, 'unit_model', 'case_a');
        error('test:NotRefused', 'Output root was accepted: %s', refused);
    catch exception
        assert(strcmp(exception.identifier, 'lamb:study:OutputRoot'), exception.message);
    end
end
fprintf('test_model_output_folder_helpers passed.\n');
end

function removeTestRoot(testRoot)
if isfolder(testRoot)
    rmdir(testRoot, 's');
end
end
