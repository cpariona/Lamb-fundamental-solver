function inside = isInsideRepository(destination)
%ISINSIDEREPOSITORY True if a file or folder to be written lies in this checkout.
%   Follows links and junctions in the part of the path that already exists;
%   the rest may be missing.
options = javaArray('java.nio.file.LinkOption', 0);
repository = java.io.File(fileparts(fileparts(mfilename('fullpath')))).toPath().toRealPath(options);
existing = java.io.File(destination).getCanonicalFile();
while ~isempty(existing) && ~existing.exists()
    existing = existing.getParentFile();
end
inside = ~isempty(existing) && existing.toPath().toRealPath(options).startsWith(repository);
end
