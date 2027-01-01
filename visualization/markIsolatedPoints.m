function markIsolatedPoints(curve)
%MARKISOLATEDPOINTS Dot each finite value of a line whose neighbors are NaN.
%   A line draws nothing there, so without a dot the value would disappear.
available = [false;isfinite(curve.YData(:));false];
isolated = find(available(2:end-1) & ~available(1:end-2) & ~available(3:end));
if ~isempty(isolated), set(curve,'Marker','.','MarkerIndices',isolated); end
end
