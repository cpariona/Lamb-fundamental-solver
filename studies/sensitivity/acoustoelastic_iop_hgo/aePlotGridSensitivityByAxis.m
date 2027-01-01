function figs = aePlotGridSensitivityByAxis(sweepResult, groupAxisName, curveAxisName, varargin)
%AEPLOTGRIDSENSITIVITYBYAXIS Plot one Cp figure per value of an AE grid-sensitivity axis.

p = inputParser();
addParameter(p, 'TitlePrefix', '', @(x)ischar(x) || isstring(x));
addParameter(p, 'CpLimits', [], @(x)isnumeric(x) && (isempty(x) || numel(x) == 2));
addParameter(p, 'PaddingFraction', 0.05, @(x)isnumeric(x) && isscalar(x) && x >= 0);
parse(p, varargin{:});

groupAxisName = char(groupAxisName);
curveAxisName = char(curveAxisName);
cpLimits = p.Results.CpLimits;
if isempty(cpLimits)
    cpLimits = computeGlobalCpLimits(sweepResult, p.Results.PaddingFraction);
end

groupValues = collectAxisValues(sweepResult, groupAxisName);
curveLevels = [];
if all(arrayfun(@(condition) isfield(condition.axisValues,curveAxisName),sweepResult.conditions))
    curveLevels = collectAxisValues(sweepResult, curveAxisName);
end
colors = orderedSweepColors(curveLevels);
figs = gobjects(1, numel(groupValues));

for g = 1:numel(groupValues)
    groupValue = groupValues(g);
    groupDisplay = "";
    fig = figure('Name', ['AE IOP/HGO grid sensitivity ', groupAxisName], 'Color', 'w');
    ax = axes(fig);
    hold(ax, 'on');
    legendHandles = gobjects(0,1);
    conditionOrder = zeros(0,1);

    for i = 1:numel(sweepResult.conditions)
        condition = sweepResult.conditions(i);
        if ~isfield(condition.axisValues, groupAxisName)
            error('Group axis "%s" was not found in condition axisValues.', groupAxisName);
        end
        if condition.axisValues.(groupAxisName) ~= groupValue
            continue;
        end

        groupDisplay = string(condition.axisValueDisplays.(groupAxisName));
        result = condition.result;
        frequency_kHz = result.frequency_Hz(:) / 1e3;
        Cp = result.phaseVelocity_mps(:);
        valid = result.validMask(:) & isfinite(frequency_kHz) & isfinite(Cp);
        if ~any(valid)
            continue;
        end

        Cp(~valid) = nan; % Keep gaps where the solver has no valid solution.
        curveLine = plot(ax, frequency_kHz, Cp, '-', 'LineWidth', 1.8, ...
            'DisplayName', char(makeCurveLabel(condition, curveAxisName)));
        markIsolatedPoints(curveLine);
        if ~isempty(colors)
            value = condition.axisValues.(curveAxisName);
            curveLine.Color = colors(curveLevels == value,:);
            legendHandles(end+1) = curveLine; %#ok<AGROW>
            conditionOrder(end+1) = value; %#ok<AGROW>
        end
    end

    xlabel(ax, 'Frequency [kHz]');
    setSweepPlotLimits(ax, 'CpAxis', 'y', 'CpLimits', cpLimits, 'PaddingFraction', p.Results.PaddingFraction);
    if isempty(legendHandles)
        legend(ax, 'Location', 'best', 'Box', 'off');
    else
        [~, order] = sort(conditionOrder);
        legend(ax, legendHandles(order), 'Location', 'best', 'Box', 'off');
    end

    if strlength(string(p.Results.TitlePrefix)) > 0
        title(ax, string(p.Results.TitlePrefix));
        subtitle(ax, sweepSymbol(groupAxisName) + " = " + groupDisplay);
    else
        title(ax, sweepSymbol(groupAxisName) + " = " + groupDisplay);
    end
    styleSweepFigure(fig, ax);

    hold(ax, 'off');
    figs(g) = fig;
end
end

function limits = computeGlobalCpLimits(sweepResult, paddingFraction)
values = [];
for i = 1:numel(sweepResult.conditions)
    result = sweepResult.conditions(i).result;
    Cp = result.phaseVelocity_mps(:);
    valid = result.validMask(:) & isfinite(Cp);
    values = [values; Cp(valid)]; %#ok<AGROW>
end
if isempty(values)
    limits = [0 1];
    return;
end
upper = max(values(:));
if ~isfinite(upper) || upper <= 0
    upper = 1;
end
limits = [0 upper * (1 + paddingFraction)];
end

function values = collectAxisValues(sweepResult, axisName)
values = [];
for i = 1:numel(sweepResult.conditions)
    condition = sweepResult.conditions(i);
    if ~isfield(condition.axisValues, axisName)
        error('Axis "%s" was not found in condition axisValues.', axisName);
    end
    values(end+1) = condition.axisValues.(axisName); %#ok<AGROW>
end
values = unique(values, 'stable');
end

function label = makeCurveLabel(condition, curveAxisName)
if isfield(condition.axisValueDisplays, curveAxisName)
    label = sweepSymbol(curveAxisName) + " = " + string(condition.axisValueDisplays.(curveAxisName));
else
    label = "condition " + string(condition.index);
end
end
