-- st:ShowCopyDialog (SaftUI-Core/utilities.lua): the read-only copy dialog,
-- Blizzard's StaticPopup with an edit box. Its edit box is Blizzard's, so the
-- dialog must not SetScript on it; Blizzard calls the definition's
-- EditBoxOnTextChanged / EditBoxOnEscapePressed / EditBoxOnEnterPressed as
-- (editBox, data) (Blizzard_StaticPopup/SharedTemplates.lua). The stub dialog
-- below plays Blizzard's part: it owns the edit box scripts and forwards to
-- the definition the same way. maxLetters and editBoxWidth are in the
-- definition because Blizzard_StaticPopup_Game/GameDialog.lua SetupEditBox only
-- sets the limit when the definition has one (else the box keeps the last
-- dialog's, 24 after a rename popup).
local st = SaftUI

local def = StaticPopupDialogs.SAFTUI_COPY_DIALOG
local TEXT = 'Saft: hello |cff00adefthere|r'
local ESCAPED = TEXT

local shown, show_args
function StaticPopup_Hide(which)
	assert(which == 'SAFTUI_COPY_DIALOG', 'unexpected dialog ' .. tostring(which))
	if shown then shown:Hide() end
end
function StaticPopup_Show(...) show_args = { ... } end

local script_calls
local function make_dialog()
	local popup = CreateFrame('Frame', 'StaticPopupCopyTest', UIParent)
	local box = CreateFrame('EditBox', 'StaticPopupCopyTestEditBox', popup)
	popup.data = { text = TEXT }
	box:SetScript('OnTextChanged', function(self) def.EditBoxOnTextChanged(self, popup.data) end)
	box:SetScript('OnEscapePressed', function(self) def.EditBoxOnEscapePressed(self, popup.data) end)
	box:SetScript('OnEnterPressed', function(self) def.EditBoxOnEnterPressed(self, popup.data) end)
	script_calls = {}
	box.SetScript = function(self, ...) script_calls[#script_calls + 1] = { ... } end
	popup.GetEditBox = function() return box end
	shown = popup
	return popup, box
end

test('the definition keeps the box unlimited, wide enough, and closes', function()
	check(def ~= nil, 'SAFTUI_COPY_DIALOG is defined')
	eq(def.maxLetters, 0, 'maxLetters 0 (no limit)')
	eq(def.editBoxWidth, 350, 'editBoxWidth')
	eq(def.hasEditBox, true, 'hasEditBox')
	eq(def.timeout, 0, 'timeout')
	eq(def.whileDead, true, 'whileDead')
	eq(def.hideOnEscape, true, 'hideOnEscape')
	eq(def.preferredIndex, 3, 'preferredIndex')
	check(type(def.button1) == 'string' and def.button1 ~= '', 'a Close button')
	check(def.text:find('%s', 1, true), 'the title is text_arg1')
end)

test('ShowCopyDialog shows the dialog with the title and the text', function()
	show_args = nil
	st:ShowCopyDialog('Copy link', 'https://example.com')
	eq(show_args[1], 'SAFTUI_COPY_DIALOG', 'dialog')
	eq(show_args[2], 'Copy link', 'text_arg1')
	eq(show_args[4].text, 'https://example.com', 'data.text')
end)

test('a nil or empty text shows nothing', function()
	show_args = nil
	st:ShowCopyDialog('Copy link', nil)
	st:ShowCopyDialog('Copy link', '')
	eq(show_args, nil, 'StaticPopup_Show not called')
end)

test('OnShow sets the text, highlights it, focuses, no SetScript', function()
	local popup, box = make_dialog()
	def.OnShow(popup, popup.data)
	eq(box:GetText(), ESCAPED, 'text')
	local h = stub.state(box).highlight
	check(h and h[1] == 0 and h[2] == -1, 'all text highlighted')
	check(box:HasFocus(), 'focused')
	eq(#script_calls, 0, 'SetScript calls')
end)

test('typing is reverted to the text', function()
	local popup, box = make_dialog()
	def.OnShow(popup, popup.data)
	box:SetText('typed over it')
	eq(box:GetText(), ESCAPED, 'after a change')
	stub.fire_script(box, 'OnTextChanged', true)
	eq(box:GetText(), ESCAPED, 'after user input')
	box:SetText('')
	eq(box:GetText(), ESCAPED, 'after clearing')
	eq(#script_calls, 0, 'SetScript calls')
end)

test('Escape and Enter hide the dialog', function()
	for _, script in ipairs({ 'OnEscapePressed', 'OnEnterPressed' }) do
		local popup, box = make_dialog()
		popup:Show()
		def.OnShow(popup, popup.data)
		check(popup:IsShown(), 'shown before ' .. script)
		stub.fire_script(box, script)
		check(not popup:IsShown(), 'hidden after ' .. script)
	end
end)

test('Blizzard keeps its handlers on the box', function()
	local popup, box = make_dialog()
	def.OnShow(popup, popup.data)
	check(box:GetScript('OnTextChanged') ~= nil, 'OnTextChanged still set')
	check(box:GetScript('OnEscapePressed') ~= nil, 'OnEscapePressed still set')
end)

test('/link goes through it with the escaped link', function()
	local LINK = '|cff0070dd|Hitem:6948::::::::1:::::::|h[Hearthstone]|h|r'
	show_args = nil
	SlashCmdList.EXTRACT_LINK(LINK)
	eq(show_args[1], 'SAFTUI_COPY_DIALOG', 'dialog')
	eq(show_args[2], 'Copy link', 'title')
	eq(show_args[4].text, '\\124cff0070dd\\124Hitem:6948::::::::1:::::::\\124h[Hearthstone]\\124h\\124r', 'escaped link')
	eq(StaticPopupDialogs.EXTRACT_LINK_DIALOG, nil, 'the old dialog is gone')
end)

test('st.icons.copy is registered', function()
	check(st.icons.copy and st.icons.copy:find('lucide-copy.tga', 1, true), 'st.icons.copy')
end)

test('after OnHide, the cleared box is not filled again (the next dialog would find the text)', function()
	local popup, box = make_dialog()
	def.OnShow(popup, popup.data)
	def.OnHide(popup, popup.data)
	box:SetText('') -- Blizzard's ClearText, after OnHide
	eq(box:GetText(), '', 'left empty')
end)
