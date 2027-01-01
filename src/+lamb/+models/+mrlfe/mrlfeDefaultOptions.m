function options = mrlfeDefaultOptions()
%MRLFEDEFAULTOPTIONS Public default numerical and policy options for mRLFE.
%   Production presets are fast, balanced, robust, and dense. They set the step
%   of the internal frequency grid. Production fallback is disabled.

options = struct();
options.numerics = struct('preset', "fast");
options.selection = struct('strategy', "adaptive");
options.fallback = struct('policy', "none");
options.quality = struct( ...
    'minValidFraction', 0.50, ...
    'maxRelativeJump', 0.25);
end
