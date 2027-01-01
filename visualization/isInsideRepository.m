function inside = isInsideRepository(destination)
%ISINSIDEREPOSITORY True if a file or folder to be written lies in this checkout.
%   Compares folder identity, not names, so a link, a junction or a network
%   share of the checkout counts as the checkout. The path may not exist yet.
options = javaArray('java.nio.file.LinkOption', 0);
repository = java.io.File(fileparts(fileparts(mfilename('fullpath')))).toPath();
existing = java.io.File(destination).getCanonicalFile();
while ~isempty(existing) && ~existing.exists()
    existing = existing.getParentFile();
end
inside = false;
if isempty(existing), return; end
folder = existing.toPath().toRealPath(options);
while ~inside && ~isempty(folder)
    inside = java.nio.file.Files.isSameFile(folder, repository);
    folder = folder.getParent();
end
end
