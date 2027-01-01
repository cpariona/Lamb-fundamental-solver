function drawNativeFitSummary(ax, estimated, details, tag)
%DRAWNATIVEFITSUMMARY Write panel B, with at most two estimates per line.
lines = strings(0,1);
for k=1:2:numel(estimated)
    lines(end+1,1) = join(estimated(k:min(k+1,end)),"; "); %#ok<AGROW>
end
lines(1) = "Estimated "+lines(1);
lines = [lines;string(details(:))];
title(ax,'B. Native fit');
for k=1:numel(lines)
    text(ax,.02,.90-.11*(k-1),char(lines(k)),'Units','normalized','Interpreter','tex', ...
        'FontName','Arial','FontSize',9,'VerticalAlignment','top','Tag',tag);
end
end
