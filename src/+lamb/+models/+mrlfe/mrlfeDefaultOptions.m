function options = mrlfeDefaultOptions()
%MRLFEDEFAULTOPTIONS Public default numerical options for mRLFE.
%   Production presets are fast, balanced, robust, and dense. They set the step
%   of the internal frequency grid.

options = struct();
options.numerics = struct('preset', "fast");
end
