function options = mrlfeDefaultOptions()
%MRLFEDEFAULTOPTIONS Public default numerical options for mRLFE.
%   Production presets are fast, balanced, robust, and dense. They set the step
%   of the internal frequency grid.

options = struct();
options.numerics = struct('preset', "fast");
options.quality = struct( ...
    'minValidFraction', 0.50, ...
    'maxRelativeJump', 0.25);
end
