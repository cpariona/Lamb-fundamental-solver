function assertOcePlatePolicyCurve(request)
% Only the raw curve recovers the selected ridge wavenumber from f/Cp.
assert(isfield(request,'curve') && isequal(string(request.curve),"raw"),'lamb:study:PlatePolicyCurve', ...
    'The Plate resolution policy requires curve = "raw" for the selected ridge peak.');
end
