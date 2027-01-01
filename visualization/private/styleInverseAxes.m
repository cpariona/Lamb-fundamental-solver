function styleInverseAxes(axesList)
%STYLEINVERSEAXES Apply the shared type scale, open frame and faint major grid.
set(axesList,'FontName','Arial','FontSize',8,'LabelFontSizeMultiplier',1.15, ...
    'LineWidth',.6,'Box','off','TickDir','out','XGrid','on','YGrid','on', ...
    'XMinorGrid','off','YMinorGrid','off','GridAlpha',.10);
for ax = reshape(axesList,1,[])
    set(ax.Title,'FontName','Arial','FontSize',10.5,'FontWeight','normal');
    set(ax.Subtitle,'FontName','Arial','FontSize',8,'FontWeight','normal');
end
end
