function test_mrlfe_neutral_seed_contract()
%TEST_MRLFE_NEUTRAL_SEED_CONTRACT Validate the neutral seed contract.

fprintf('\nRunning mRLFE neutral seed contract test...\n');
fprintf('------------------------------------------\n');

for branch = ["A0Like" "S0Like"]
    seeds = cell(1, 2);
    for firstFrequency_Hz = [100 8000]
        request = localRequest(branch, 0.05, "fast");
        request.frequency_Hz = linspace(firstFrequency_Hz, 12000, 20).';
        configuration = lamb.models.mrlfe.configuration.mrlfeResolveConfiguration(request);
        problem = lamb.models.mrlfe.core.mrlfeBuildProblem(configuration);
        [seed, seedResult] = lamb.models.mrlfe.tracking.mrlfeBuildSeed(problem, configuration);
        seeds{1 + (firstFrequency_Hz == 8000)} = seed;
    end
    assert(isequal(seeds{1}, seeds{2}), ...
        'The seed must not depend on the requested frequencies.');
    assert(seed.valid && isfinite(seed.Cp) && seed.Cp > 0, 'The seed must be a valid root.');
    assert(string(seed.family) == branch, 'Seed branch family changed.');
    assert(string(seedResult.model) == "rayleigh_lamb", ...
        'The seed must come from the public Rayleigh-Lamb solver.');

    modeName = char(erase(branch, "Like"));
    otherModeName = char(erase(setdiff(["A0Like", "S0Like"], branch), "Like"));
    assert(isfield(seedResult.modes, modeName) && ~isfield(seedResult.modes, otherModeName), ...
        'The requested mRLFE branch must map to only its RL fundamental branch.');
    assert(seed.Cp == seedResult.modes.(modeName).phaseVelocity_mps(1), ...
        'The seed must equal the mapped RL root.');
end

fprintf('mRLFE neutral seed contract test passed.\n');
end

function request = localRequest(branch, etaS, preset)
request = struct();
request.branch = string(branch);
request.frequency_Hz = linspace(1000, 12000, 20).';
request.material = struct('mu_Pa', 75e3, 'etaS_Pas', etaS, 'rho_kgm3', 1000, 'nu', 0.4999);
request.geometry = struct('thickness_m', 0.5e-3);
request.fluid = struct('density_kgm3', 1000, 'soundSpeed_mps', 1500);
request.numerics = struct('preset', string(preset));
request.selection = struct('strategy', "adaptive");
request.fallback = struct('policy', "none");
end
