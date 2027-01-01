function map = mapOceAlphaGammaGroups(assembly,mask)
% Map contributing original rows to registered QH frequencies or native Pulse bins.
if isfield(assembly,'physicalFrequency_Hz')
    groups=assembly.physicalFrequency_Hz;
    groupName='physicalFrequency_Hz';
else
    groups=assembly.lineage.sourceBinIndex;
    groupName='sourceBinIndex';
end
rows=find(mask);
observed=assembly.experimental.frequency_Hz;
if isfield(assembly,'groupMap') && isequal(mask,assembly.experimental.validMask)
    map=assembly.groupMap;
    % A caller can review different rows, bin identities or frequencies.
    % Reuse the prepared partition only while it describes the supplied rows.
    mappedRows=vertcat(map.sourceRows{:});
    counts=cellfun(@numel,map.sourceRows);
    if ismember(groupName,map.Properties.VariableNames) && all(diff(map.(groupName))>0) && ...
            isequal(sort(mappedRows),rows) && ...
            isequal(groups(mappedRows),repelem(map.(groupName),counts)) && ...
            isequal(observed(mappedRows),repelem(map.observedFrequency_Hz,counts))
        return
    end
end
[group,~,id]=unique(groups(rows));
sourceRows=accumarray(id,rows,[],@(v){sort(v)});
frequency=cellfun(@(v) observed(v(1)),sourceRows);
assert(all(observed(rows)==frequency(id)), ...
    'lamb:study:MixedGroupFrequency','A physical group contains different observed frequencies.');
map=table(group,frequency,sourceRows,'VariableNames', ...
    {groupName,'observedFrequency_Hz','sourceRows'});
end
