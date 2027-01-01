function outputFolder = resolveStudyOutputFolder(outputRoot, modelFolderName, taskName)
%RESOLVESTUDYOUTPUTFOLDER Create <root>/<model>/<task>/<run time> for one study run.
%   An empty OUTPUTROOT is for exploration: the run goes to the system
%   temporary folder, which may be cleaned. To keep results, supply an
%   absolute folder outside the repository. Each run gets its own folder, so
%   no run overwrites another.
outputRoot = string(outputRoot);
if isempty(outputRoot) || outputRoot == ""
    outputRoot = fullfile(string(tempdir), "lamb_fundamental_solver_studies");
end
file = java.io.File(outputRoot);
assert(file.isAbsolute(), 'lamb:study:OutputRoot', ...
    'Supply an absolute output folder.');
% Compare resolved paths, so that ".." or letter case cannot hide the repository.
repository = lower(string(java.io.File(fileparts(fileparts(mfilename('fullpath')))).getCanonicalPath()));
requested = lower(string(file.getCanonicalPath()));
assert(~startsWith(requested + filesep, repository + filesep), 'lamb:study:OutputRoot', ...
    'Keep generated results outside the repository.');

taskFolder = fullfile(outputRoot, modelFolderName, taskName);
run = string(datetime('now', 'Format', 'yyyyMMdd_HHmmss_SSS'));
outputFolder = fullfile(taskFolder, run);
assert(~isfolder(outputFolder), 'lamb:study:OutputExists', ...
    'The run folder already exists: %s', outputFolder);
mkdir(outputFolder);
end
