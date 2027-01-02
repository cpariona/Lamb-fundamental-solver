function fig = plotGroupMeanModelComparison(comparison,label,varargin)
%PLOTGROUPMEANMODELCOMPARISON Show group means, repetitions and two model predictions.
%   COMPARISON holds the tables groups, repetitions and models, with RMSE in m/s
%   on the same means. LABEL is the plain-text title, one element per line.
%   Nothing is fitted or evaluated here: a model without a valid prediction has no
%   curve, and then no RMSE is shown. Predictions are drawn at every measured group
%   frequency.
%   Only rows with SAMPLEDFORDISPLAY have markers; the vertical limits and the RMSE
%   use all of them. The figure flags an AE fit that is not natively accepted and a
%   model with as many parameters as means, whose RMSE carries no information.
%   'Visible' is "on" (default) or "off". COMPARISON is kept in FIG.UserData.
p=inputParser;
addParameter(p,'Visible','on',@(x) any(string(x)==["on","off"]));
parse(p,varargin{:});
groups=sortrows(comparison.groups,'frequency_Hz');
repetitions=comparison.repetitions;
shownGroups=groups(groups.sampledForDisplay,:);
shownRepetitions=repetitions(repetitions.sampledForDisplay,:);
fig=figure('Color','w','Units','centimeters','Position',[2 2 17.8 11], ...
    'Visible',p.Results.Visible,'Name',char(strjoin(string(label),' | ')),'UserData',comparison);
try
    ax=axes(fig);hold(ax,'on');
    plot(ax,shownRepetitions.frequency_Hz/1e3,shownRepetitions.Cp_mps,'LineStyle','none','Marker','o', ...
        'MarkerSize',3.5,'MarkerFaceColor',[.68 .72 .76],'MarkerEdgeColor','none', ...
        'DisplayName','Repetitions','Tag','comparison_repetitions');
    plot(ax,shownGroups.frequency_Hz/1e3,shownGroups.meanCp_mps,'LineStyle','none','Marker','s', ...
        'MarkerSize',6,'MarkerFaceColor','#142B45','MarkerEdgeColor','none', ...
        'DisplayName','Group mean','Tag','comparison_means');
    names=["Rayleigh-Lamb A0","AE-"+char(945)+char(947)+" A0"];
    columns=["rayleighLambCp_mps","alphaGammaCp_mps"];
    colors=[213 94 0;0 114 178]/255;
    styles=["-.","--"];
    for k=1:2
        if ~comparison.models.predictionValid(k),continue;end
        name=names(k);
        if comparison.models.nativeAccepted(k)==0,name=name+" (not natively accepted)";end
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
    note=string(sprintf('%d group means from %d observations',height(groups),height(repetitions)));
    if ~all(repetitions.sampledForDisplay)
        note=note+sprintf('; %d means and %d observations drawn', ...
            height(shownGroups),height(shownRepetitions));
    end
    exact=comparison.models.parameterCount>=height(groups);
    if comparison.status~="available"
        note(end+1)="Comparative RMSE unavailable ("+comparison.reason+")";
    elseif any(exact)
        note(end+1)="As many parameters as means, so the RMSE is not informative: "+ ...
            strjoin(names(exact),", ");
    end
    subtitle(ax,note,'Interpreter','none');
    styleInverseAxes(ax);
    legend(ax,'Location','southoutside','NumColumns',2,'Box','off','Interpreter','none', ...
        'FontName','Arial','FontSize',8);
catch exception
    close(fig);rethrow(exception);
end
end
