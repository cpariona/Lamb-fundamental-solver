function assertOceAlphaGammaPolicyCurve(request)
% Only the raw curve recovers the selected ridge wavenumber from f/Cp.
assert(isfield(request,'curve') && isequal(string(request.curve),"raw"),'lamb:study:AlphaGammaPolicyCurve', ...
    'The AE alpha-gamma resolution policy requires curve = "raw" for the selected ridge peak.');
end
