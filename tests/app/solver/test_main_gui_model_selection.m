function test_main_gui_model_selection()
%TEST_MAIN_GUI_MODEL_SELECTION Disable the Rayleigh-Lamb mode boxes when unused.
before = findall(groot, 'Type', 'figure');
LambFundamental_GUI;
fig = setdiff(findall(groot, 'Type', 'figure'), before);
cleanup = onCleanup(@() delete(fig)); %#ok<NASGU>

boxes = findall(fig, 'Type', 'uicheckbox');
rlTab = findall(fig, 'Type', 'uitab', 'Title', 'Rayleigh-Lamb');
modes = findall(rlTab, 'Type', 'uicheckbox');
assert(numel(modes) == 2 && all([modes.Enable]), 'Rayleigh-Lamb uses A0 and S0.');
values = [modes.Value];

for name = ["mRLFE real-k", "Compute AE A0-like"]
    model = boxes(string({boxes.Text}) == name);
    select(model, true);
    assert(~any([modes.Enable]), '%s does not use the A0 and S0 boxes.', name);
    assert(isequal([modes.Value], values), 'The mode choice must be kept.');
    select(model, false);
    assert(all([modes.Enable]), 'Rayleigh-Lamb must recover the A0 and S0 boxes.');
end
fprintf('Main GUI model selection test passed.\n');
end

function select(box, value)
box.Value = value;
box.ValueChangedFcn(box, []);
end
