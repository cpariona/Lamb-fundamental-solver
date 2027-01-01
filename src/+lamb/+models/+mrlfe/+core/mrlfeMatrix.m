function M = mrlfeMatrix(k, omega, material, geometry, mrlfeParams)
% Build the 5-by-5 modified Rayleigh-Lamb fluid-loaded matrix.
%
% Fields vary as exp(1i*(omega*t - k*x)). With viscosity the shear modulus is
% muStar = mu + 1i*omega*etaS, k is complex, and a wave that decays along +x has
% imag(k) < 0. The fluid field is exp(alphaF*(z + d)) with real(alphaF) >= 0, so
% that it vanishes far below the layer.
%
% Unknowns are [A, B, C, D, AF]. Columns 1 and 4 carry the factors k/alpha and
% k/beta. Without them they vanish at alpha = 0 and beta = 0, and the
% determinant has roots there (c equal to a bulk speed) that are not waves.
%
% geometry.thickness is the total layer thickness and d is half-thickness.

rhoS = material.rho;
rhoF = mrlfeParams.fluidDensity;
cF = mrlfeParams.fluidSoundSpeed;
d = geometry.thickness / 2;

useComplexLambda = getFieldOrDefault(mrlfeParams, 'useComplexLambda', false);
if useComplexLambda
    lambdaValue = material.lambda + 1i * omega * getFieldOrDefault(mrlfeParams, 'etaL', 0);
else
    lambdaValue = material.lambda;
end
muStar = material.mu + 1i * omega * getFieldOrDefault(mrlfeParams, 'etaS', 0);

% sqrt returns the root with nonnegative real part.
alphaF = sqrt(k.^2 - (omega / cF).^2);
alpha = sqrt(k.^2 - rhoS * omega.^2 ./ (lambdaValue + 2 * muStar));
beta = sqrt(k.^2 - rhoS * omega.^2 ./ muStar);
sinhAlpha = k * sinhOver(alpha, d);
sinhBeta = k * sinhOver(beta, d);

k2 = k.^2;
beta2 = beta.^2;
common = k2 + beta2;

M = zeros(5, 5);

% Surface exposed to air, z = +d: sigma_zz = 0.
M(1,1) = common * sinhAlpha;
M(1,2) = 2 * k * beta * sinh(beta * d);
M(1,3) = common * cosh(alpha * d);
M(1,4) = 2 * k2 * cosh(beta * d);
M(1,5) = 0;

% Surface exposed to air, z = +d: sigma_zr = 0.
M(2,1) = 2 * k2 * cosh(alpha * d);
M(2,2) = common * cosh(beta * d);
M(2,3) = 2 * k * alpha * sinh(alpha * d);
M(2,4) = common * sinhBeta;
M(2,5) = 0;

% Fluid interface, z = -d: normal stress continuity.
M(3,1) = -common * sinhAlpha;
M(3,2) = -2 * k * beta * sinh(beta * d);
M(3,3) = common * cosh(alpha * d);
M(3,4) = 2 * k2 * cosh(beta * d);
M(3,5) = rhoF * omega^2 / muStar;

% Fluid interface, z = -d: sigma_zr = 0.
M(4,1) = 2 * k2 * cosh(alpha * d);
M(4,2) = common * cosh(beta * d);
M(4,3) = -2 * k * alpha * sinh(alpha * d);
M(4,4) = -common * sinhBeta;
M(4,5) = 0;

% Fluid interface, z = -d: normal displacement continuity.
M(5,1) = k * cosh(alpha * d);
M(5,2) = k * cosh(beta * d);
M(5,3) = -alpha * sinh(alpha * d);
M(5,4) = -k * sinhBeta;
M(5,5) = -alphaF;
end

function y = sinhOver(s, d)
% sinh(s*d)/s, continuous at s = 0.
if s == 0
    y = d;
else
    y = sinh(s * d) / s;
end
end

function value = getFieldOrDefault(s, name, defaultValue)
if isfield(s, name)
    value = s.(name);
else
    value = defaultValue;
end
end
