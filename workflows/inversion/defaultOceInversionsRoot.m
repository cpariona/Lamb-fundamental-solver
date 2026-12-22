function inversionsRoot = defaultOceInversionsRoot(experimentRoot)
%DEFAULTOCEINVERSIONSROOT Return OCE_Inversions beside OCE_Experiments.
% Returns "" when experimentRoot is not OCE_Experiments/<experiment>.
experimentRoot=replace(string(experimentRoot),char(92),"/");
while endsWith(experimentRoot,"/") && strlength(experimentRoot)>1
    experimentRoot=extractBefore(experimentRoot,strlength(experimentRoot));
end
[experimentsRoot,experimentName]=fileparts(char(experimentRoot));
[containerRoot,folderName,suffix]=fileparts(experimentsRoot);
inversionsRoot="";
if strcmpi([folderName suffix],"OCE_Experiments") && ...
        ~isempty(experimentName) && ~isempty(containerRoot)
    inversionsRoot=fullfile(string(containerRoot),"OCE_Inversions");
end
end
