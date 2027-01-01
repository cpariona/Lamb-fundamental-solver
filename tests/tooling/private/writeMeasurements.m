function writeMeasurements(measurements, outputFile)
%WRITEMEASUREMENTS Write a new CSV outside the repository.
file = java.io.File(outputFile);
root = java.io.File(testRepositoryRoot(mfilename('fullpath')));
inside = startsWith(lower(string(file.getCanonicalPath())) + filesep, ...
    lower(string(root.getCanonicalPath())) + filesep);
assert(file.isAbsolute() && ~inside, 'testTooling:OutputFile', ...
    'OutputFile must be an absolute path outside the repository.');
assert(~isfile(outputFile), 'testTooling:OutputExists', 'File already exists: %s', outputFile);
if ~isfolder(fileparts(outputFile)), mkdir(fileparts(outputFile)); end
writetable(measurements, outputFile);
fprintf('Wrote %s\n', outputFile);
end
