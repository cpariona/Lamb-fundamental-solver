function aeValidateRequest(params, varargin)
%AEVALIDATEREQUEST Validate maintained AE request fields without tightening shapes.

p = inputParser;
addParameter(p, 'Context', "iopSolver", @(x)ischar(x) || isstring(x));
addParameter(p, 'Frequency', [], @isnumeric);
parse(p, varargin{:});

switch string(p.Results.Context)
    case "iopSolver"
        required = {'IOP', 'R', 'thickness', 'mu', 'k1', 'k2', ...
            'rho', 'rhoF', 'fluidBulkModulus', 'frequency'};
        for i = 1:numel(required)
            if ~isfield(params, required{i})
                error('Missing required acoustoelastic IOP/HGO atlas parameter: %s', required{i});
            end
        end
    case "directAtlas"
        required = {'alpha','beta','gamma','thickness','rho','rhoF', ...
            'fluidBulkModulus','frequency'};
        for i = 1:numel(required)
            if ~isfield(params, required{i})
                error('Missing required Acoustoelastic IOP/HGO atlas-branch parameter: %s', required{i});
            end
        end
    case "fitting"
        frequency = p.Results.Frequency;
        if isempty(frequency) || any(~isfinite(frequency)) || any(frequency <= 0)
            error('frequency_Hz must contain positive finite values.');
        end
        required = {'IOP', 'R', 'thickness', 'mu', 'k1', 'k2', ...
            'rho', 'rhoF', 'fluidBulkModulus'};
        for i = 1:numel(required)
            if ~isfield(params, required{i})
                error('Missing AE IOP/HGO fitting parameter: %s.', required{i});
            end
        end
        if ~(params.R > 0 && params.thickness > 0 && params.mu > 0 && ...
                params.k1 >= 0 && params.k2 >= 0) || ...
                ~isfinite(lamb.models.acoustoelastic_iop_hgo.constitutive.aeComputePrestressSigma( ...
                params.IOP, params.R, params.thickness))
            error('lamb:ae:InvalidParameters', ...
                ['R, thickness and mu must be positive, k1 and k2 must not be ' ...
                 'negative, and the prestress must be finite.']);
        end
    otherwise
        error('aeValidateRequest:InvalidContext', ...
            'Unknown AE validation context "%s".', string(p.Results.Context));
end

unknown = setdiff(fieldnames(params), [required, {'frequency'}]);
if ~isempty(unknown)
    error('lamb:ae:UnknownParameter', ...
        'Unknown AE IOP/HGO parameter: %s.', strjoin(unknown, ', '));
end
end
