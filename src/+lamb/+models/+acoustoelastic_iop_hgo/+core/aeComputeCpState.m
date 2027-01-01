function state = aeComputeCpState(alpha, beta, gamma, rho, rhoF, fluidBulkModulus, c)
%AECOMPUTECPSTATE Precompute AE quantities that depend only on Cp.

[s1, s2, rootInfo] = lamb.models.acoustoelastic_iop_hgo.core.aeComputeSRoots(alpha, beta, gamma, rho, c);
xi = sqrt(complex(1 - (c^2 * rhoF / fluidBulkModulus)));

state = struct();
state.c = c;
state.s1 = s1;
state.s2 = s2;
state.xi = xi;
state.fluidCoupling = 1i * rhoF * c^2 / gamma;
state.rootInfo = rootInfo;
end
