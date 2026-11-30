-- A copy icon beside the chat line under the mouse. Clicking it opens Core's
-- copy dialog with that line as plain text. Nothing is written to Blizzard's chat
-- frames or their font strings (.agents/taint.md): the driver only reads
-- `visibleLines` (the ScrollingMessageFrame's font strings; both clients), their
-- rects, text and alpha.
local st = SaftUI
local CHT = st:GetModule('Chat')

local ICON_SIZE = 12
local GAP = 2 -- between the icon and the line
local GUTTER = ICON_SIZE + 4 -- the strip left of a line where the icon sits
local THROTTLE = 0.05
local REST_ALPHA = 0.6

local issecretvalue = issecretvalue or function() return false end

-- A line's text without its markup: colors, textures, atlases and hyperlinks
-- (down to the shown text), `||` as `|`. nil for nil, a non-string and a secret.
function CHT.PlainText(text)
	if type(text) ~= 'string' or issecretvalue(text) then return nil end
	text = text:gsub('||', '\1') -- parked, so `||c` isn't read as a color code
	text = text:gsub('|c%x%x%x%x%x%x%x%x', '')
	text = text:gsub('|cn[^:|]*:', '')
	text = text:gsub('|r', '')
	text = text:gsub('|T.-|t', '')
	text = text:gsub('|A.-|a', '')
	text = text:gsub('|H.-|h(.-)|h', '%1')
	text = text:gsub('\1', '|')
	return (text:gsub('^%s+', ''):gsub('%s+$', ''))
end

-- The index of the first line holding (x, y), the strip `gutter` left of it
-- included; nil for none. A line with no rect (not laid out yet) is skipped.
function CHT.LineAt(lines, x, y, gutter)
	for i, line in ipairs(lines) do
		local left, right, top, bottom = line:GetLeft(), line:GetRight(), line:GetTop(), line:GetBottom()
		if left and right and top and bottom
			and top >= y and y >= bottom and left - gutter <= x and x <= right then
			return i
		end
	end
end

-- The line to give an icon: shown text that isn't faded out and isn't secret.
local function Usable(line)
	if not line then return false end
	local text = line:GetText()
	if type(text) ~= 'string' or issecretvalue(text) or text == '' then return false end
	return line:GetAlpha() ~= 0
end

local function Tint(button)
	local r, g, b = st:Color('text', 'normal'):GetRGB()
	button.icon:SetVertexColor(r, g, b)
end

function CHT:EnableCopyLines()
	if self.copyButton then return end

	local button = CreateFrame('Button', 'SaftUIChatCopyButton', UIParent)
	button:SetFrameStrata('HIGH')
	button:SetSize(ICON_SIZE, ICON_SIZE)
	button.icon = button:CreateTexture(nil, 'OVERLAY')
	button.icon:SetAllPoints()
	if st.icons.copy then button.icon:SetTexture(st.icons.copy) end
	Tint(button)
	button.icon:SetAlpha(REST_ALPHA)
	button:Hide()
	button:SetScript('OnEnter', function(self) self.icon:SetAlpha(1) end)
	button:SetScript('OnLeave', function(self) self.icon:SetAlpha(REST_ALPHA) end)
	button:SetScript('OnShow', function(self) Tint(self) end)
	button:SetScript('OnHide', function(self) self.icon:SetAlpha(REST_ALPHA) end)
	self.copyButton = button

	-- The line the button is on, read again at click time (a line's text changes as
	-- messages arrive).
	local current
	button:SetScript('OnClick', function()
		if not current then return end
		local text = CHT.PlainText(current:GetText())
		if text and text ~= '' then st:ShowCopyDialog('Copy message', text) end
	end)

	local function Hovered()
		for id = 1, NUM_CHAT_WINDOWS or 10 do
			local frame = _G['ChatFrame' .. id]
			if frame and frame:IsShown() and frame.visibleLines then
				local scale = frame:GetEffectiveScale()
				local cx, cy = GetCursorPosition()
				local x, y = cx / scale, cy / scale
				local left, right, top, bottom = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
				if left and x >= left - GUTTER and x <= right and y <= top and y >= bottom then
					local index = CHT.LineAt(frame.visibleLines, x, y, GUTTER)
					return index and frame.visibleLines[index]
				end
			end
		end
	end

	local elapsed = 0
	local driver = CreateFrame('Frame', nil, UIParent)
	self.copyDriver = driver
	driver:SetScript('OnUpdate', function(_, dt)
		elapsed = elapsed + dt
		if elapsed < THROTTLE then return end
		elapsed = 0
		if not CHT.config.copy.lines then
			current = nil
			button:Hide()
			return
		end
		-- Keep the line while the cursor is on the button itself.
		if current and button:IsShown() and button:IsMouseOver() then return end
		local line = Hovered()
		if Usable(line) then
			if line ~= current or not button:IsShown() then
				current = line
				button:ClearAllPoints()
				button:SetPoint('RIGHT', line, 'LEFT', -GAP, 0)
			end
			button:Show()
		else
			current = nil
			button:Hide()
		end
	end)
end
