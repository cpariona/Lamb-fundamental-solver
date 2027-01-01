function [representative,map] = reduceOceAlphaGammaGroups(assembly,mask,statistic)
% Reduce selected Cp within registered QH frequencies or native Pulse bins.
% A representative has one measured frequency. Retain its original row indices.
original=assembly.experimental;
map=mapOceAlphaGammaGroups(assembly,mask);
frequency=map.observedFrequency_Hz;
speed=cellfun(@(rows) statistic(original.Cp_mps(rows)),map.sourceRows);
representative=struct('frequency_Hz',frequency,'Cp_mps',speed, ...
    'validMask',true(size(speed)),'conditionId',original.conditionId,'directionId',original.directionId);
if numel(unique(frequency))~=numel(frequency)
    representative.independentFrequencyGroupId=(1:numel(frequency))';
end
end
