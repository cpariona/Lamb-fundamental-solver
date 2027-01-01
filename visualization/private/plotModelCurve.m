function handle = plotModelCurve(ax, x, y, tag)
%PLOTMODELCURVE Draw stored predictions without joining unavailable values.
handle = plot(ax,x,y,'-.','Color','#202020','LineWidth',1.5, ...
    'DisplayName','Model','Tag',tag);
markIsolatedPoints(handle);
end
