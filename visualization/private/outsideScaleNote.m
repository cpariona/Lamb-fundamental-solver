function note = outsideScaleNote(scale)
%OUTSIDESCALENOTE Report values beyond the displayed limits; empty if none.
note = strings(0,1);
if scale.outsideCount==0, return; end
if scale.minimumOutside==scale.maximumOutside
    note = string(sprintf('Data outside: %d; %.4g %s', ...
        scale.outsideCount,scale.minimumOutside,scale.unit));
else
    note = string(sprintf('Data outside: %d; [%.3g, %.3g] %s', ...
        scale.outsideCount,scale.minimumOutside,scale.maximumOutside,scale.unit));
end
end
