function [representative,map] = reduceOcePlateGroups(assembly,mask,statistic)
% Reduce selected Cp within registered QH frequencies or native Pulse bins.
% A representative has one measured frequency. Retain its original row indices.
original=assembly.experimental;
if isfield(assembly,'physicalFrequency_Hz')
    groups=assembly.physicalFrequency_Hz;
    groupName='physicalFrequency_Hz';
else
    groups=assembly.lineage.sourceBinIndex;
    groupName='sourceBinIndex';
end
rows=find(mask);
[group,~,id]=unique(groups(rows));
sourceRows=accumarray(id,rows,[],@(v){sort(v)});
frequency=cellfun(@(v) original.frequency_Hz(v(1)),sourceRows);
assert(all(original.frequency_Hz(rows)==frequency(id)), ...
    'lamb:study:MixedGroupFrequency','A physical group contains different observed frequencies.');
speed=accumarray(id,original.Cp_mps(rows),[],statistic);
map=table(group,frequency,sourceRows,'VariableNames', ...
    {groupName,'observedFrequency_Hz','sourceRows'});
representative=struct('frequency_Hz',frequency,'Cp_mps',speed, ...
    'validMask',true(size(speed)),'conditionId',original.conditionId,'directionId',original.directionId);
if numel(unique(frequency))~=numel(frequency)
    representative.independentFrequencyGroupId=(1:numel(frequency))';
end
end
