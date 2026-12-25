function family = guiFindFitModelFamily(modelFamily)
%GUIFINDFITMODELFAMILY Return the registered fitting family with this id.

families = guiGetFitModelConfiguration().modelFamilies;
index = find(string({families.id}) == string(modelFamily), 1);
if isempty(index)
    error('guiFindFitModelFamily:UnknownModelFamily', ...
        'Unknown fitting model family: %s.', string(modelFamily));
end
family = families(index);
end
