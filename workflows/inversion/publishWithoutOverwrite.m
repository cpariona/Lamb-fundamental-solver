function publishWithoutOverwrite(staging,destination)
%PUBLISHWITHOUTOVERWRITE Publish a staged MAT without replacing an existing file.
% Same-folder move without REPLACE_EXISTING: a destination that appeared after
% the preflight check is refused, never replaced. Requires the MATLAB JVM; without
% it this errors rather than risk overwriting.
noOptions=javaArray('java.nio.file.CopyOption',0);
from=java.nio.file.Paths.get(char(staging),javaArray('java.lang.String',0));
to=java.nio.file.Paths.get(char(destination),javaArray('java.lang.String',0));
try
    java.nio.file.Files.move(from,to,noOptions);
catch exception
    assert(~isfile(destination),'lamb:study:OutputExists', ...
        'Refusing to overwrite an existing output MAT.');
    rethrow(exception);
end
end
