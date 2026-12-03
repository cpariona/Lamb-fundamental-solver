function [colors, markers] = inverseSeriesStyle(seriesCount)
%INVERSESERIESSTYLE Use navy for one observational series and category C for groups.
palette = [0 114 178; 213 94 0; 0 158 115; 204 121 167; 86 180 233; 123 106 160] / 255;
% Distinct shapes keep close repetitions identifiable in grayscale.
shapes = {'o','s','d','^','v','p','>','<','h'};
series = 0:seriesCount-1;
colors = palette(1 + mod(series,size(palette,1)),:);
markers = shapes(1 + mod(series,numel(shapes)));
if seriesCount == 1
    colors = [20 43 69] / 255;
end
end
