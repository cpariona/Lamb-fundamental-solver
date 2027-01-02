function fig = plotGroupMeanModelComparison(comparison,label,varargin)
%PLOTGROUPMEANMODELCOMPARISON Show group means, repetitions and two model predictions.
%   COMPARISON holds the tables groups, repetitions and models, with RMSE in m/s
%   on the same means. LABEL is the plain-text title. Nothing is fitted or
%   evaluated here: a model without a valid prediction has no curve, and then no
%   RMSE is shown. Predictions are drawn only at the measured group frequencies.
%   'Visible' is "on" (default) or "off". COMPARISON is kept in FIG.UserData.
p=inputParser;
addParameter(p,'Visible','on',@(x) any(string(x)==["on","off"]));
parse(p,varargin{:});
groups=sortrows(comparison.groups,'frequency_Hz');
repetitions=comparison.repetitions;
fig=figure('Color','w','Units','centimeters','Position',[2 2 17.8 11], ...
    'Visible',p.Results.Visible,'Name',char(label),'UserData',comparison);
try
    ax=axes(fig);hold(ax,'on');
    plot(ax,repetitions.frequency_Hz/1e3,repetitions.Cp_mps,'LineStyle','none','Marker','o', ...
        'MarkerSize',3.5,'MarkerFaceColor',[.68 .72 .76],'MarkerEdgeColor','none', ...
        'DisplayName','Repetitions','Tag','comparison_repetitions');
    plot(ax,groups.frequency_Hz/1e3,groups.meanCp_mps,'LineStyle','none','Marker','s', ...
        'MarkerSize',6,'MarkerFaceColor','#142B45','MarkerEdgeColor','none', ...
        'DisplayName','Group mean','Tag','comparison_means');
    names=["Rayleigh-Lamb A0","AE-"+char(945)+char(947)+" A0"];
    columns=["rayleighLambCp_mps","alphaGammaCp_mps"];
    colors=[213 94 0;0 114 178]/255;
    styles=["-.","--"];
    for k=1:2
        if ~comparison.models.predictionValid(k),continue;end
        name=names(k);
        if comparison.status=="available"
            name=name+sprintf(', RMSE = %.3f m/s',comparison.models.rmse_mps(k));
        end
        markIsolatedPoints(plot(ax,groups.frequency_Hz/1e3,groups.(columns(k)),styles(k), ...
            'Color',colors(k,:),'LineWidth',1.5,'DisplayName',name,'Tag',columns(k)));
    end
    ylim(ax,resolveInversePhaseSpeedLimits([repetitions.Cp_mps;groups.meanCp_mps; ...
        groups.rayleighLambCp_mps;groups.alphaGammaCp_mps]));
    xlim(ax,[0 1.03*max(groups.frequency_Hz)/1e3]);
    xlabel(ax,'Frequency [kHz]');ylabel(ax,'Phase speed [m/s]');
    title(ax,label,'Interpreter','none');
    note=sprintf('%d group means from %d observations',height(groups),height(repetitions));
    if comparison.status~="available"
        note={note,char("Comparative RMSE unavailable ("+comparison.reason+")")};
    end
    subtitle(ax,note,'Interpreter','none');
    styleInverseAxes(ax);
    legend(ax,'Location','southoutside','NumColumns',2,'Box','off','Interpreter','none', ...
        'FontName','Arial','FontSize',8);
catch exception
    close(fig);rethrow(exception);
end
end
