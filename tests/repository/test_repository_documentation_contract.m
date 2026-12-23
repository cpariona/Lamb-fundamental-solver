function test_repository_documentation_contract()
%TEST_REPOSITORY_DOCUMENTATION_CONTRACT Validate maintained documentation references.

repoRoot = testRepositoryRoot(mfilename('fullpath'));
markdownPaths = gitTrackedMarkdown(repoRoot);
assert(~isempty(markdownPaths), 'Documentation scan must include tracked Markdown files.');

canonicalPaths = [
    "README.md"
    "AGENTS.md"
    "docs/repository/final_architecture.md"
    "docs/repository/validation_status.md"
    "src/+lamb/+models/+rayleigh_lamb/AGENTS.md"
    "src/+lamb/+models/+mrlfe/AGENTS.md"
    "src/+lamb/+models/+acoustoelastic_iop_hgo/AGENTS.md"
];
assert(all(ismember(canonicalPaths, markdownPaths)), ...
    'Documentation scan is missing canonical repository context.');

for i = 1:numel(markdownPaths)
    path = markdownPaths(i);
    text = string(fileread(fullfile(repoRoot, path)));
    assertRelativeLinks(repoRoot, path, text);
    assertCodeSpanPaths(repoRoot, path, text);
    assertRunnableRunTargets(repoRoot, path, text);
end

assertNoRetiredOwnerPaths(repoRoot, markdownPaths);

fprintf('Repository documentation contract test passed.\n');
end

function assertNoRetiredOwnerPaths(repoRoot, documentPaths)
retiredPaths = ["analysis/", "app/main/", "app/shared/"];
for i = 1:numel(documentPaths)
    documentPath = documentPaths(i);
    text = string(fileread(fullfile(repoRoot, documentPath)));
    for j = 1:numel(retiredPaths)
        assert(~contains(text, retiredPaths(j)), ...
            'Retired owner path remains in %s: %s', documentPath, retiredPaths(j));
    end
end
end

function assertRelativeLinks(repoRoot, documentPath, text)
tokens = regexp(char(text), '!?(?<!\!)\[[^\]]*\]\(([^)]+)\)', 'tokens');
for i = 1:numel(tokens)
    target = string(tokens{i}{1});
    target = stripAngleBrackets(strtrim(target));
    if target == "" || startsWith(target, ["#", "http://", "https://", "mailto:"])
        continue;
    end
    target = extractBefore(target + "#", "#");
    target = replace(target, "%20", " ");
    resolved = fullfile(repoRoot, fileparts(documentPath), target);
    assert(isfile(resolved) || isfolder(resolved), ...
        'Broken relative Markdown link in %s: %s', documentPath, target);
end
end

function assertCodeSpanPaths(repoRoot, documentPath, text)
tokens = regexp(char(text), '`([^`\r\n]+)`', 'tokens');
for i = 1:numel(tokens)
    value = string(strtrim(tokens{i}{1}));
    if contains(value, ["*", "<", ">", "|", " -> "]) || startsWith(value, "Results/")
        continue;
    end
    if ~isempty(regexp(value, '^standards/.+\.md$', 'once'))
        assertCentralDocument(repoRoot, documentPath, text, value);
        continue;
    end
    if value == "AGENTS.md"
        resolved = fullfile(repoRoot, value);
    elseif isempty(regexp(value, '^(?:app|docs|examples|integrations|src|studies|tests|visualization|workflows)/.+\.(?:m|md)$', 'once'))
        if isempty(regexp(value, '^(?:\.\./|[A-Za-z0-9_.-]+/)*[A-Za-z0-9_.-]+\.md$', 'once'))
            continue;
        end
        resolved = fullfile(repoRoot, fileparts(documentPath), value);
    else
        resolved = fullfile(repoRoot, value);
    end
    assert(isfile(resolved), 'Documented repository file does not exist in %s: %s', documentPath, value);
end
end

function assertCentralDocument(repoRoot, documentPath, text, value)
% standards/ belongs to the Research-Automation checkout, never to this repository.
assert(contains(text, "Research-Automation"), ...
    'Central document cited without naming Research-Automation in %s: %s', documentPath, value);
assert(~isfile(fullfile(repoRoot, value)), ...
    'Central document duplicated in this repository: %s', value);
checkout = centralCheckout();
if checkout == ""
    fprintf('Not verified, no central checkout on this machine: %s\n', value);
    return;
end
assert(isfile(fullfile(checkout, value)), ...
    'Central document cited in %s does not exist in Research-Automation: %s', documentPath, value);
end

function checkout = centralCheckout()
% research-auto owns the machine configuration described in root AGENTS.md and
% reports its resolved paths. The gate also runs without it.
checkout = "";
config = string(getenv("RESEARCH_AUTOMATION_CONFIG"));
if config == ""
    config = fullfile(string(java.lang.System.getProperty("user.home")), ...
        ".research-automation", "machine.toml");
end
if ~isfile(config)
    return;
end
[status, output] = system('research-auto doctor');
try
    report = jsondecode(output);
catch
    assert(status ~= 0, 'research-auto doctor returned an unreadable report.');
    fprintf('research-auto is not available on this machine.\n');
    return;
end
assert(status == 0, 'research-auto rejected the machine configuration: %s', output);
central = report.paths.research_automation_repo;
if central.configured
    checkout = string(central.path);
    assert(central.exists, 'Configured Research-Automation checkout does not exist: %s', checkout);
end
end

function assertRunnableRunTargets(repoRoot, documentPath, text)
singleQuoted = regexp(char(text), 'run\s*\(\s*''([^'']+\.m)''\s*\)', 'tokens');
doubleQuoted = regexp(char(text), 'run\s*\(\s*"([^"]+\.m)"\s*\)', 'tokens');
tokens = [singleQuoted, doubleQuoted];
for i = 1:numel(tokens)
    target = string(tokens{i}{1});
    resolved = fullfile(repoRoot, target);
    assert(isfile(resolved), ...
        'Documented run target does not exist in %s: %s', documentPath, target);
end
end

function value = stripAngleBrackets(value)
if startsWith(value, "<") && endsWith(value, ">")
    value = extractBetween(value, 2, strlength(value) - 1);
end
end

function paths = gitTrackedMarkdown(repoRoot)
[status, output] = system(sprintf('git -C "%s" ls-files --cached --others --exclude-standard "*.md"', repoRoot));
assert(status == 0, 'Could not enumerate tracked Markdown files.');
paths = replace(splitlines(string(strtrim(output))), "\", "/");
paths(paths == "") = [];
paths = unique(paths,'stable');
paths = paths(arrayfun(@(p)isfile(fullfile(repoRoot, p)), paths));
end
