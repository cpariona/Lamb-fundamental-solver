function assertOceDirectionCompatibility(sources, directionIndices)
%ASSERTOCEDIRECTIONCOMPATIBILITY Require one direction identity across a pool.
%   SOURCES is a nonempty vector from oce.results.recoverSummaryObservations.
%   Only each source's scientific_result and result_file are used.
%   DIRECTIONINDICES selects one dispersion.directions index per source.
%   Reference is "canonical" when acquisition.angular_mapping exists and
%   "storage_frame" otherwise. Reference, scan-axis index, signed side,
%   unsigned axis angle and oriented full-circle angle (degrees) must match
%   exactly. A mismatch raises lamb:oceIntegration:IncompatibleAngularDirection
%   and reports both result files and their identities.
%   The distance behind the speeds must also match: the projected lateral axis,
%   or the anterior arc length with equal parameters when
%   dispersion.spatial_coordinate exists. A mismatch raises
%   lamb:oceIntegration:IncompatibleSpatialCoordinate. Nothing is converted.

first = directionIdentity(sources(1).scientific_result, directionIndices(1));
coordinate = spatialCoordinate(sources(1).scientific_result);
for row = 2:numel(sources)
    current = directionIdentity(sources(row).scientific_result, directionIndices(row));
    if ~isequal(first, current)
        error('lamb:oceIntegration:IncompatibleAngularDirection', ...
            ['Incompatible angular directions in "%s" (%s, scan_axis_%d:%s, axis %.17g deg, full circle %.17g deg) ' ...
            'and "%s" (%s, scan_axis_%d:%s, axis %.17g deg, full circle %.17g deg).'], ...
            sources(1).result_file, first.reference, first.axisIndex, first.side, first.axisAngle, first.fullAngle, ...
            sources(row).result_file, current.reference, current.axisIndex, current.side, current.axisAngle, current.fullAngle);
    end
    if ~isequal(coordinate, spatialCoordinate(sources(row).scientific_result))
        error('lamb:oceIntegration:IncompatibleSpatialCoordinate', ...
            ['"%s" and "%s" measured phase speed along different spatial coordinates or ' ...
            'with different arc-length parameters.'], ...
            sources(1).result_file, sources(row).result_file);
    end
end
end

function parameters = spatialCoordinate(result)
parameters = struct('method', "projected_lateral");
if isfield(result.dispersion, 'spatial_coordinate')
    parameters = result.dispersion.spatial_coordinate.parameters;
end
end

function identity = directionIdentity(result, index)
direction = result.dispersion.directions(index);
reference = "storage_frame";
if isfield(result.acquisition, 'angular_mapping')
    reference = "canonical";
end
identity = struct('reference', reference, 'axisIndex', direction.scan_axis_index, ...
    'side', direction.direction, 'axisAngle', result.dispersion.scan_axis_angles_deg(direction.scan_axis_index), ...
    'fullAngle', result.angular.full_circle_angles_deg(result.angular.source_direction_indices == index));
end
