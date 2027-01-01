function test_ae_exact_secular_roots()
%TEST_AE_EXACT_SECULAR_ROOTS Compare atlasA0 with exact roots of the secular equation.
%
% The references are A0 roots of the original cosh/sinh determinant (Li et al.
% 2024, Eq. A17 with element (5,4) corrected), computed in 250-digit arithmetic.
% Cases 1 and 2 cover rounding noise at high frequency and with stiff fibres. In
% case 3 (k1 = 0) the false root s1 = s2 lies at sqrt(sigma/rho) = 3.6576 m/s, and
% the real branch crosses it at 1015.95 Hz. Case 4 starts above half the bulk
% shear speed at 300 Hz. In case 5 the A0 root at 368.3131 Hz is s1 = s2 itself.

frequency_Hz = [500 2000 8000 15000 30000];
% thickness [m], mu [Pa], k1 [Pa], k2, IOP [mmHg], frequency [Hz], exact phase speed [m/s]
cases = { ...
    550e-6, 64e3, 50e3, 200, 15, frequency_Hz, [3.1577454394 5.26636761193 7.05130280481 7.49899381505 7.77081700257]; ...
    550e-6, 64e3, 1000e3, 500, 12, frequency_Hz, [3.70654643093 5.7565410842 7.314436048 7.73755439788 8.02823860592]; ...
    550e-6, 64e3, 0, 0, 15, [500 1015.95 2000 8000 15000 30000], ...
        [2.80202187367 3.65758651974 4.68259324235 6.59783094049 6.82918393242 6.83617343434]; ...
    891e-6, 17e3, 67.9e3, 1.4, 32.1, [300 2000 8000 15000 30000], ...
        [2.96383668072 4.58438994108 5.19524924903 5.31144978538 5.35918404389]; ...
    300e-6, 1000e3, 0, 0, 4, [368.3131 2000 8000], [2.55740582083 6.38222079544 12.9069410496]};

for preset = ["Fast", "Robust"]
    options = lamb.models.acoustoelastic_iop_hgo.configuration.aeResolveConfiguration( ...
        struct(), 'NumericalPreset', preset);
    for n = 1:size(cases, 1)
        params = struct('R', 7.8e-3, 'rho', 1060, 'rhoF', 1000, 'fluidBulkModulus', 2.2e9, ...
            'thickness', cases{n,1}, 'mu', cases{n,2}, 'k1', cases{n,3}, 'k2', cases{n,4}, ...
            'IOP', cases{n,5}*133.322, 'frequency', cases{n,6});
        result = lamb.models.acoustoelastic_iop_hgo.aeSolveBranch(params, options);
        assert(all(result.validMask), 'Case %d (%s) lost part of the A0 branch.', n, preset);
        relativeError = abs(result.phaseVelocity_mps(:) ./ cases{n,7}(:) - 1);
        assert(max(relativeError) < 1e-6, ...
            'Case %d (%s) differs from the exact A0 root by %.2g.', n, preset, max(relativeError));
    end
end
fprintf('test_ae_exact_secular_roots passed. atlasA0 follows the exact A0 roots.\n');
end
