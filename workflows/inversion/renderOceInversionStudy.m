function [fig,figureEvidence,figurePaths] = renderOceInversionStudy(study, inputs, nativeResult, review, family)
%RENDEROCEINVERSIONSTUDY Render original OCE rows without changing fit masks.
% Optional study.displayLimits holds renderer limit options shared by
% comparable cases, such as PhaseSpeedLimits and ResidualLimits. The limits in
% use are returned in figureEvidence.displayLimits.
fig=[];figureEvidence=struct();figurePaths=struct();
if ~study.showFigure,return;end
review=normalizeInverseProvenance(review);
if study.saveResult && isfile(study.resultFile)
    % A displayed MAT reference may not silently acquire new scientific claims.
    saved=load(study.resultFile,'review');
    assert(isfield(saved,'review'),'lamb:study:HistoricalReviewMissing', ...
        'The referenced MAT lacks an archived scientific review.');
    assertOceInversionReviewMatch(saved.review,review);
end
experimental=inputs.assembly.experimental;
r=inputs.observationReview;
displayRows=[];
if study.excitationMode=="Pulse"
    % Source-bin identity, not shared Hz, controls visible Pulse glyphs.
    displayRows=oceInversionGraphicRows( ...
        r,inputs.graphicSamplingMapping,numel(experimental.frequency_Hz));
end
label=string(study.displayLabel);
if strlength(strtrim(label))==0
    label=string(study.sampleId)+" | "+string(study.subexperimentId)+ ...
        " | axis "+string(study.scanAxisIndex)+" "+string(study.direction);
    label=replace(label,"_","\_"); % Preserve literal IDs under the native TeX title interpreter.
end
reference=string(study.resultFile);
if ~study.saveResult,reference="Reviewed in-memory native request";end
provenance=struct('label',label, ...
    'material',string(inputs.sourceMetadata.material(1)), ...
    'sourceReference',reference,'originalResultReferences',inputs.sourceResultFiles, ...
    'modelAssumptionsJustification',review.modelAssumptionsJustification,'physicalReview',review, ...
    'repetitionId',r.repetitionId);
% Empty overrides leave the native model title/subtitle intact.
if strlength(strtrim(string(study.displayLabel)))>0
    provenance.displayLabel=string(study.displayLabel);
end
if strlength(strtrim(string(study.displaySubtitle)))>0
    provenance.displaySubtitle=string(study.displaySubtitle);
end
visible="off";
if ~isfield(study,'figureVisible')||study.figureVisible
    visible="on";
end
limitOptions={};
if isfield(study,'displayLimits'),limitOptions=namedargs2cell(study.displayLimits);end
if family=="RayleighLamb"
    [fig,figureEvidence]=plotRlFitDiagnostics(nativeResult,provenance, ...
        'DisplayObservationMask',displayRows,'Visible',visible,limitOptions{:});
elseif family=="mRLFE"
    [fig,figureEvidence]=plotMrlfeFitDiagnostics(nativeResult,provenance, ...
        'DisplayObservationMask',displayRows,'Visible',visible,limitOptions{:});
elseif family=="AcoustoelasticIOPHGO"
    [fig,figureEvidence]=plotAeIopHgoFitDiagnostics(nativeResult,provenance, ...
        'DisplayObservationMask',displayRows,'Visible',visible,limitOptions{:});
else
    if isfield(inputs.assembly,'groupMap')
        % A mean can span repetitions. Use its contributing original rows
        % for display sampling and leave per-acquisition provenance in the map.
        provenance=rmfield(provenance,'repetitionId');
        if ~isempty(displayRows)
            displayRows=cellfun(@(rows) any(displayRows(rows)),inputs.assembly.groupMap.sourceRows);
        end
        if ~isfield(provenance,'displaySubtitle')
            provenance.displaySubtitle="Arithmetic mean Cp per physical frequency group";
        end
    else
        provenance.sourceMasks=struct('valid_mask',r.ridgeValid, ...
        'interpolated_mask',r.interpolated,'extrapolated_mask',r.extrapolated);
    end
    [fig,figureEvidence]=plotAeAlphaGammaFitDiagnostics(nativeResult,provenance, ...
        'DisplayMode',"robust",'DisplayObservationMask',displayRows,'Visible',visible,limitOptions{:});
end
% Also close a hidden figure if a later step fails.
if visible=="off",closeHidden=onCleanup(@()close(fig));end %#ok<NASGU>
for panel=["dispersion","regression","residuals";"PhaseSpeedLimits","RegressionLimits","ResidualLimits"]
    ax=findall(fig,'Type','axes','-regexp','Tag',"_"+panel(1)+"$");
    if ~isempty(ax),figureEvidence.displayLimits.(panel(2))=ax(1).YLim;end
end
if visible=="on",drawnow;end
if study.exportFigure
    figurePaths=saveInverseFigure(fig,study.figureFolder,study.figureName);
end
if visible=="off",clear closeHidden;fig=[];end
end
