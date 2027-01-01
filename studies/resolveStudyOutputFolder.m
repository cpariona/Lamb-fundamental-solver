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
assert(java.io.File(outputRoot).isAbsolute(), 'lamb:study:OutputRoot', ...
    'Supply an absolute output folder.');
run = string(datetime('now', 'Format', 'yyyyMMdd_HHmmss_SSS'));
taskFolder = fullfile(outputRoot, modelFolderName, taskName);
outputFolder = fullfile(taskFolder, run);
% Compare resolved paths, so that ".." or letter case cannot hide the repository.
repository = lower(string(java.io.File(fileparts(fileparts(mfilename('fullpath')))).getCanonicalPath()));
requested = lower(string(java.io.File(outputFolder).getCanonicalPath()));
assert(~startsWith(requested, repository + filesep), 'lamb:study:OutputRoot', ...
    'Keep generated results outside the repository.');

if ~isfolder(taskFolder), mkdir(taskFolder); end
% Java creates the folder only if it is absent, also when two sessions compete.
created = java.io.File(outputFolder).mkdir();
assert(created, 'lamb:study:OutputFolder', 'Could not create a new run folder: %s', outputFolder);
end
