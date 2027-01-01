function styleSweepFigure(fig, ax)
%STYLESWEEPFIGURE Apply one size, type scale and axis wording to sweep figures.
set(fig,'Color','w','Units','centimeters');
fig.Position(3:4) = [12 8.5];
set(ax,'FontName','Arial','FontSize',8,'LabelFontSizeMultiplier',1.15, ...
    'LineWidth',.6,'Box','off','TickDir','out','XGrid','on','YGrid','on', ...
    'XMinorGrid','off','YMinorGrid','off','GridAlpha',.10);
set(ax.Title,'FontName','Arial','FontSize',10.5,'FontWeight','normal');
set(ax.Subtitle,'FontName','Arial','FontSize',8,'FontWeight','normal');
ylabel(ax,'Phase speed [m/s]');
end
