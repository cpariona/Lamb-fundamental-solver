function colors = orderedSweepColors(values)
%ORDEREDSWEEPCOLORS Map numeric sweep levels from light to dark (Terran D).
[levels,~,rank] = unique(values(:),'sorted');
if numel(levels) < 2
    colors = repmat([40 122 140] / 255,numel(values),1);
    return;
end
stops = [169 211 219; 127 186 198; 85 159 176; 47 132 152; 31 94 116; 20 43 69] / 255;
palette = interp1(linspace(0,1,size(stops,1)),stops,linspace(0,1,numel(levels)));
colors = palette(rank,:);
end
