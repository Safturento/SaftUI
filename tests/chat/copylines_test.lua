-- SaftUI-Chat's copy icon on the hovered chat line (SaftUI-Chat/copylines.lua).
-- Real: copylines.lua, chat's config.lua, Core's helpers. Stand-ins: the chat
-- frames (plain Frames named ChatFrame1.. with Blizzard's `visibleLines`, font
-- strings laid out by hand) and st:ShowCopyDialog (Core's, Task 1), which records
-- its calls. Nothing may be written onto the chat frames or their lines.
load_core_helpers()
load_saftui('SaftUI-Chat/config.lua')
apply_defaults()
load_saftui('SaftUI-Chat/chatframe.lua')
load_saftui('SaftUI-Chat/copylines.lua')

local st = SaftUI
local CHT = st:GetModule('Chat')
st:BindModuleConfig(CHT, 'chat')
local S = load_test_file('lib/secrets.lua')

local shown = {}
function st:ShowCopyDialog(title, text) shown[#shown + 1] = { title = title, text = text } end

test('PlainText strips the markup', function()
	eq(CHT.PlainText('|cffff0000red|r text'), 'red text', 'color')
	eq(CHT.PlainText('|cnCHAT_SAY_COLOR:said|r hi'), 'said hi', 'named color')
	eq(CHT.PlainText('|Hplayer:Bob:1|h[Bob]|h: hi'), '[Bob]: hi', 'player link')
	eq(CHT.PlainText('got |cff0070dd|Hitem:19019::::|h[Thunderfury]|h|r'), 'got [Thunderfury]', 'item link')
	eq(CHT.PlainText('a |TInterface\\Icons\\X:0|t b'), 'a  b', 'texture')
	eq(CHT.PlainText('a |A:atlas:12:12|a b'), 'a  b', 'atlas')
	eq(CHT.PlainText('a || b'), 'a | b', 'escaped pipe')
	eq(CHT.PlainText('  padded  '), 'padded', 'trimmed')
	eq(CHT.PlainText(nil), nil, 'nil')
	eq(CHT.PlainText(5), nil, 'not a string')
	local restore = S.install()
	eq(CHT.PlainText(S.secret()), nil, 'secret')
	restore()
end)

local function line(l, r, t, b)
	return { GetLeft = function() return l end, GetRight = function() return r end,
		GetTop = function() return t end, GetBottom = function() return b end }
end

test('LineAt finds the line under the cursor, with the gutter on the left', function()
	local lines = { line(100, 300, 120, 108), line(100, 300, 108, 96), {
		GetLeft = function() end, GetRight = function() end, GetTop = function() end, GetBottom = function() end } }
	eq(CHT.LineAt(lines, 150, 114, 16), 1, 'inside the first')
	eq(CHT.LineAt(lines, 150, 100, 16), 2, 'inside the second')
	eq(CHT.LineAt(lines, 90, 114, 16), 1, 'in the gutter')
	eq(CHT.LineAt(lines, 80, 114, 16), nil, 'left of the gutter')
	eq(CHT.LineAt(lines, 301, 114, 16), nil, 'right of the line')
	eq(CHT.LineAt(lines, 150, 90, 16), nil, 'below the lines')
end)

-- Chat windows: ChatFrame1 at the screen's left (100,300 wide), two lines.
NUM_CHAT_WINDOWS = 2
local function window(id, x, y)
	local frame = CreateFrame('Frame', 'ChatFrame' .. id, UIParent)
	frame:SetSize(300, 100)
	frame:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', x, y)
	frame.visibleLines = {}
	for i = 1, 2 do
		local fs = frame:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
		fs:SetSize(300, 12)
		fs:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', 0, (i - 1) * 12)
		fs:SetText('line ' .. i)
		frame.visibleLines[i] = fs
	end
	return frame
end
local w1, w2 = window(1, 100, 100), window(2, 500, 100)
w2:Hide()

CHT:EnableCopyLines()
local button = _G.SaftUIChatCopyButton

local function hover(x, y)
	stub.cursor_x, stub.cursor_y = x * UIParent:GetEffectiveScale(), y * UIParent:GetEffectiveScale()
	stub.fire_script(CHT.copyDriver, 'OnUpdate', 0.1)
end

test('the button exists once, hidden, a 12 px copy icon on UIParent', function()
	check(button, 'SaftUIChatCopyButton')
	eq(button:GetParent(), UIParent, 'parent')
	eq(button:GetWidth(), 12, 'width')
	eq(button:GetHeight(), 12, 'height')
	check(not button:IsShown(), 'hidden')
	CHT:EnableCopyLines()
	eq(_G.SaftUIChatCopyButton, button, 'a second call makes no second button')
end)

test('hovering a line puts the button to its left; leaving hides it', function()
	hover(200, 105) -- line 1 spans y 100..112
	check(button:IsShown(), 'shown')
	eq(button:GetRight() + 2, w1.visibleLines[1]:GetLeft(), 'right of the button 2 left of the line')
	hover(200, 115) -- line 2
	check(button:IsShown(), 'shown on line 2')
	eq(button:GetRight() + 2, w1.visibleLines[2]:GetLeft(), 'still left of the line')
	hover(10, 10)
	check(not button:IsShown(), 'off the chat')
end)

test('a hidden chat window is skipped', function()
	hover(600, 105)
	check(not button:IsShown(), 'ChatFrame2 is hidden')
end)

test('faded, empty and secret lines get no button', function()
	local l = w1.visibleLines[1]
	l:SetAlpha(0)
	hover(200, 105)
	check(not button:IsShown(), 'alpha 0')
	l:SetAlpha(1)
	l:SetText('')
	hover(200, 105)
	check(not button:IsShown(), 'empty')
	l:SetText('line 1')
	local restore = S.install()
	local secret = S.secret()
	rawset(l, 'GetText', function() return secret end)
	hover(200, 105)
	check(not button:IsShown(), 'secret')
	rawset(l, 'GetText', nil)
	restore()
	hover(200, 105)
	check(button:IsShown(), 'back to normal')
end)

test('the button keeps its line while the cursor is on it', function()
	hover(200, 105)
	local gx = button:GetLeft() + 1
	hover(gx, 105)
	check(button:IsShown(), 'cursor on the button')
	hover(gx, 108) -- still on the button (12 high, centered on line 1)
	check(button:IsShown(), 'still')
end)

test('a click opens the copy dialog with the line as plain text, read at click time', function()
	hover(200, 105)
	w1.visibleLines[1]:SetText('|cff00ff00hello|r world')
	shown = {}
	stub.fire_script(button, 'OnClick', 'LeftButton')
	eq(#shown, 1, 'one dialog')
	eq(shown[1].title, 'Copy message', 'title')
	eq(shown[1].text, 'hello world', 'text')
end)

test('with the toggle off the button hides', function()
	hover(200, 105)
	check(button:IsShown(), 'shown')
	CHT.config.copy.lines = false
	hover(200, 105)
	check(not button:IsShown(), 'hidden')
	CHT.config.copy.lines = true
end)

test('PlainText drops Battle.net name codes and turns |n into a space', function()
	eq(CHT.PlainText('|HBNplayer:|Kq1|k:1|h[|Kq1|k]|h: hi'), '[]: hi', 'BN name code gone')
	eq(CHT.PlainText('a|nb'), 'a b', 'newline')
end)

test('a hidden line (Blizzard hides a line with no message, its old text kept) gets no button', function()
	local l = w1.visibleLines[1]
	l:Hide()
	hover(200, 105)
	check(not button:IsShown(), 'hidden line')
	l:Show()
	hover(200, 105)
	check(button:IsShown(), 'shown again')
	hover(10, 10)
end)

test('another frame under the mouse (the addon compartment) does not hide it; it sits just over its chat window', function()
	local cover = CreateFrame('Frame', nil, UIParent)
	local had = GetMouseFoci
	GetMouseFoci = function() return { cover } end
	w1:SetFrameStrata('LOW')
	w1:SetFrameLevel(5)
	hover(200, 105)
	check(button:IsShown(), 'shown')
	eq(button:GetFrameStrata(), 'LOW', "the chat window's strata")
	eq(button:GetFrameLevel(), 15, 'ten levels over it')
	GetMouseFoci = had
	hover(10, 10)
end)

test('secret line positions are skipped, not compared', function()
	local restore = S.install()
	local secret = S.secret()
	local l = w1.visibleLines[1]
	rawset(l, 'GetTop', function() return secret end)
	hover(200, 105)
	check(not button:IsShown(), 'no button, no error')
	rawset(l, 'GetTop', nil)
	restore()
end)

test('the icon rests dim and lights under hover (the glyph states keep their hooks)', function()
	local icon = button.icon
	local r0 = icon:GetVertexColor()
	stub.fire_script(button, 'OnEnter')
	local r1 = icon:GetVertexColor()
	check(r1 > r0, 'brighter under hover')
	stub.fire_script(button, 'OnLeave')
	eq(icon:GetVertexColor(), r0, 'back to rest')
end)
