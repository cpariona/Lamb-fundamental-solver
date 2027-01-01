function writeMeasurements(measurements, outputFile)
%WRITEMEASUREMENTS Write a new CSV outside the repository.
assert(java.io.File(outputFile).isAbsolute() && ~isInsideRepository(outputFile), 'testTooling:OutputFile', ...
    'OutputFile must be an absolute path outside the repository.');
assert(~isfile(outputFile), 'testTooling:OutputExists', 'File already exists: %s', outputFile);
if ~isfolder(fileparts(outputFile)), mkdir(fileparts(outputFile)); end
writetable(measurements, outputFile);
fprintf('Wrote %s\n', outputFile);
end
