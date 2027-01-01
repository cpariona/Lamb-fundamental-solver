function branch = mrlfeFollowRoot(seed, problem, mrlfeParams)
%MRLFEFOLLOWROOT Follow one root of det(M) = 0 from the seed to the solve grid.
%
% The seed is a Rayleigh-Lamb mode at a low frequency. The root is followed
% while one quantity changes at a time:
%
%   1. fluid density, from zero to its value;
%   2. shear viscosity, from zero to its value;
%   3. frequency, from the seed to the first solve frequency and then along the
%      solve grid.
%
% The mode is kept by continuity, so no candidates have to be ranked. Without
% viscosity k stays real. With viscosity k is complex: the phase speed is
% omega/real(k) and the amplitude decays as exp(imag(k)*x), with imag(k) < 0. A
% search along real k cannot find this root. It finds the real k closest to
% singular, which departs from real(k) as the damping grows.
%
% If the root is lost, the branch ends there. It is never replaced.

omega = 2*pi*problem.frequencySolve_Hz(:);
k = complex(nan(size(omega)));
cutIndex = nan;

fluidDensity = mrlfeParams.fluidDensity;
etaS = mrlfeParams.etaS;
solve = @(predicted, omega, fluidDensity, etaS) ...
    solveRoot(predicted, omega, fluidDensity, etaS, mrlfeParams, problem);

kFrom = solve(seed.k, seed.omega, 0, 0);
kFrom = advance(kFrom, 0, 0, 1, @(p, fraction) solve(p, seed.omega, fraction*fluidDensity, 0));
if etaS > 0
    kFrom = advance(kFrom, 0, 0, 1, @(p, fraction) solve(p, seed.omega, fluidDensity, fraction*etaS));
end

logFrom = log(seed.omega);
slope = 1;
atFrequency = @(p, logOmega) solve(p, exp(logOmega), fluidDensity, etaS);
for j = 1:numel(omega)
    [k(j), slope] = advance(kFrom, slope, logFrom, log(omega(j)), atFrequency);
    if isnan(k(j))
        cutIndex = j;
        break;
    end
    kFrom = k(j);
    logFrom = log(omega(j));
end

branch = struct();
branch.name = problem.branch;
branch.family = problem.branch;
branch.frequency = problem.frequencySolve_Hz(:);
branch.omega = omega;
branch.k = k;
branch.kReal = real(k);
branch.attenuation = -imag(k);
branch.Cp = omega ./ real(k);
branch.kThickness = real(k) * problem.geometry.thickness;
branch.validCp = isfinite(branch.Cp);
branch.valid = branch.validCp;
branch.cutIndex = cutIndex;
end

function [k, slope] = advance(k, slope, from, to, solve)
% Follow the root while a parameter goes from FROM to TO. SLOPE is the change of
% log(k) per unit of the parameter and gives the prediction. Steps are at most
% 0.1, which is 10 % in frequency, and are halved when no root is found next to
% the prediction.
step = 0.1;
while from ~= to && ~isnan(k)
    target = from + sign(to - from) * min(step, abs(to - from));
    next = solve(k * exp(slope * (target - from)), target);
    if ~isnan(next)
        slope = log(next / k) / (target - from);
        k = next;
        from = target;
    elseif step > 1e-4
        step = step / 2;
    else
        k = nan;
    end
end
end

function k = solveRoot(predicted, omega, fluidDensity, etaS, mrlfeParams, problem)
% Secant iteration on det(M). Returns NaN unless it converges to a root less
% than 0.2 % away from the prediction. Otherwise the caller shortens the step, so
% that modes separated by more than that are not exchanged.
mrlfeParams.fluidDensity = fluidDensity;
mrlfeParams.etaS = etaS;
matrix = @(k) lamb.models.mrlfe.core.mrlfeMatrix(k, omega, problem.material, problem.geometry, mrlfeParams);
% det(M) grows as k^10*exp(2*k*thickness). Dividing by that factor does not move
% the roots and keeps the values in range.
scaledDeterminant = @(k) det(matrix(k) / k^2) * exp(-2 * k * problem.geometry.thickness);

k = nan;
previous = predicted * (1 + 1e-5);
current = predicted;
fPrevious = scaledDeterminant(previous);
fCurrent = scaledDeterminant(current);
for iteration = 1:30
    if fCurrent == 0
        step = 0;
    else
        step = -fCurrent * (current - previous) / (fCurrent - fPrevious);
    end
    previous = current;
    fPrevious = fCurrent;
    current = current + step;
    fCurrent = scaledDeterminant(current);
    if abs(step) <= 1e-8 * abs(current)
        break;
    end
end
converged = isfinite(fCurrent) && abs(step) <= 1e-8 * abs(current) && ...
    abs(current - predicted) <= 0.002 * abs(predicted);
if converged
    singularValues = svd(matrix(current));
    if singularValues(end) <= 1e-6 * singularValues(1)
        k = current;
    end
end
end
