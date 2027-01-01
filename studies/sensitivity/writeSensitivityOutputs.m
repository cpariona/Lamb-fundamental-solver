function outputFolder = writeSensitivityOutputs(outputRoot, familyName, taskName, filePrefix, baseParams, options, sweepMetadata, sweepResults, sweepSummary)
%WRITESENSITIVITYOUTPUTS Write the standard sensitivity-study artifacts.

if nargin < 7 || isempty(sweepMetadata)
    sweepMetadata = struct();
end

outputFolder = resolveStudyOutputFolder(outputRoot, familyName, taskName);
filePrefix = string(filePrefix);

writetable(sweepSummary, fullfile(outputFolder, filePrefix + "_branch_summary.csv"));
codeRevision = studyCodeRevision();
save(fullfile(outputFolder, filePrefix + "_workspace.mat"), ...
    'baseParams', 'options', 'sweepMetadata', 'sweepResults', 'sweepSummary', 'codeRevision', '-v7.3');
end
