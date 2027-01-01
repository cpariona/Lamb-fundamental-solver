function revision = studyCodeRevision()
%STUDYCODEREVISION Return the Git commit of this code, with "-dirty" if edited.
%   Saved next to parameters and options, it identifies the solver that ran.
root = fileparts(fileparts(mfilename('fullpath')));
[status, text] = system(sprintf('git -C "%s" describe --always --dirty --abbrev=40 --exclude "*"', root));
revision = "unavailable";
if status == 0, revision = strtrim(string(text)); end
end
