function [M, aux] = aeBuildMatrix(alpha, beta, gamma, h, rho, rhoF, fluidBulkModulus, f, c, options, cpState)
%AEBUILDMATRIX Build the 5x5 acoustoelastic matrix in a scaled exponential basis.
%
% The rows are the five boundary conditions of Appendix Eq. A17 of Li et al.
% 2024. The solid occupies 0 <= x3 <= h, the aqueous humor is a semi-infinite
% fluid at x3 = 0, and the anterior surface x3 = h is stress-free.
%
% The paper writes the stream function with cosh(s*k*x3) and sinh(s*k*x3) for
% s = s1, s2. When s*k*h is large both grow like exp(s*k*h)/2 and differ by
% less than the rounding error: two columns become numerically equal and the
% smallest singular value is rounding noise. This function starts from the
% equivalent pair
%
%   p(x3) = exp(-s*k*x3)      decays away from the fluid interface
%   q(x3) = exp(-s*k*(h-x3))  decays away from the anterior surface
%
% which stays bounded because Re(s) >= 0. The pair loses a solution when
% s1 = 0 (p = q) and when s1 = s2 (same pair twice). Both make the determinant
% vanish although no wave exists, so the columns are the combinations that
% stay independent there, with r = (p - q)/s:
%
%   p1,  r1,  (p2 - p1)/(s2 - s1),  (r2 - r1)/(s2 - s1),  fluid amplitude.
%
% Row 2 is divided by gamma so that every row is dimensionless. Since
% p = cosh - sinh and q = exp(-s*k*h)*(cosh + sinh),
%
%   det(M) = det(M_A17) * 4*exp(-(s1+s2)*k*h) / (gamma*s1*s2*(s2-s1)^2),
%
% so M and A17 have the same modal roots, and only the false roots s1 = 0 and
% s1 = s2 are removed.
%
% The printed A17 has cosh(s1*k*h) in element (5,4). It is a misprint for
% cosh(s2*k*h), because that column is the field sinh(s2*k*x3).

if nargin < 10 || isempty(options)
    options = lamb.models.acoustoelastic_iop_hgo.aeDefaultOptions();
end
if nargin < 11 || isempty(cpState)
    cpState = lamb.models.acoustoelastic_iop_hgo.core.aeComputeCpState(alpha, beta, gamma, rho, rhoF, fluidBulkModulus, c);
end

k = 2*pi*f/c;
kh = k*h;
s1 = cpState.s1;
s2 = cpState.s2;

% The combinations have finite limits at s1 = s2 and s1 = 0, where they are
% evaluated with a small separation. The roots of det(M) do not change when s1
% and s2 are exchanged or when s1 changes sign, so a separation that keeps the
% mean displaces them only to second order.
separation = 1e-6;
if abs(s2 - s1) < separation
    meanRoot = (s1 + s2)/2;
    s1 = meanRoot - separation/2;
    s2 = meanRoot + separation/2;
end
if abs(s1) < separation
    s1 = separation;
end

[p1, r1] = boundaryColumns(s1, s2, kh);
[p2, r2] = boundaryColumns(s2, s1, kh);
fluid = [0; cpState.fluidCoupling; -1i*cpState.xi; 0; 0];
M = [p1, r1, (p2 - p1)/(s2 - s1), (r2 - r1)/(s2 - s1), fluid];

if isfield(options, 'normalizeRows') && options.normalizeRows
    M = normalizeMatrixRows(M);
end

if nargout > 1
    aux = struct();
    aux.k = k;
    aux.kh = kh;
    aux.s1 = s1;
    aux.s2 = s2;
    aux.xi = cpState.xi;
    aux.rootInfo = cpState.rootInfo;
end
end

function [p, r] = boundaryColumns(s, otherS, kh)
% Boundary rows of p = exp(-s*k*x3) and r = (p - q)/s. Rows: shear traction,
% normal traction and normal displacement at the fluid interface x3 = 0, then
% shear and normal traction at the anterior surface x3 = h.
shear = s^2 + 1;
normal = s*(otherS^2 + 1);
decay = exp(-s*kh);
p = [shear; -normal; 1; shear*decay; -normal*decay];
q = [shear*decay; normal*decay; decay; shear; normal];
r = (p - q)/s;
end

function Mout = normalizeMatrixRows(Min)
Mout = Min;
for r = 1:size(Mout, 1)
    scale = norm(Mout(r, :));
    if isfinite(scale) && scale > 0
        Mout(r, :) = Mout(r, :) ./ scale;
    end
end
end
