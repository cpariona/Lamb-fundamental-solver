function symbol = sweepSymbol(parameter)
%SWEEPSYMBOL Return the TeX symbol of a swept model parameter.
%   h is the current full thickness, as in the inverse figures.
symbol = replace(string(parameter), ...
    ["thickness","etaS","rho","mu","nu","k1","k2"], ...
    ["h","\eta_{S}","\rho","\mu","\nu","k_{1}","k_{2}"]);
end
