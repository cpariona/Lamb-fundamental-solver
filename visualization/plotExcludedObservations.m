function handle = plotExcludedObservations(ax, x, y, tag)
%PLOTEXCLUDEDOBSERVATIONS Mark rows outside the fixed fitting mask.
handle = plot(ax,x,y,'x','Color',[.8 .12 .12],'MarkerSize',4,'LineWidth',.8, ...
    'LineStyle','none','DisplayName','Excluded from fit','Tag',tag);
end
