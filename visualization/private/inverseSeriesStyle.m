function [colors, markers] = inverseSeriesStyle(labels)
%INVERSESERIESSTYLE Give each series a category C color tied to its identity.
%   A positive-integer label, such as a repetition ID, always takes the same
%   color, whichever other series a figure contains. Other labels take colors
%   in order. One series without an identity uses navy.
palette = [0 114 178; 213 94 0; 0 158 115; 204 121 167; 86 180 233; 123 106 160] / 255;
% Distinct shapes keep close series identifiable in grayscale.
shapes = {'o','s','d','^','v','p','>','<','h'};
labels = string(labels(:));
series = (1:numel(labels))';
ids = double(labels);
if all(isfinite(ids) & ids>=1 & ids==fix(ids)), series = ids; end
colors = palette(1 + mod(series-1,size(palette,1)),:);
markers = shapes(1 + mod(series'-1,numel(shapes)));
if isscalar(labels) && any(labels==["","unspecified"])
    colors = [20 43 69] / 255;
end
end
