-- A copy icon beside the chat line under the mouse. Clicking it opens Core's
-- copy dialog with that line as plain text. Nothing is written to Blizzard's chat
-- frames or their font strings (.agents/taint.md): the driver only reads
-- `visibleLines` (the ScrollingMessageFrame's font strings; both clients), their
-- rects, text, alpha and whether they're shown. On retail a line holding a secret
-- message can have secret text, sizes and positions, so every read is guarded.
local st = SaftUI
local CHT = st:GetModule('Chat')

local ICON_SIZE = 12
local GAP = 2 -- between the icon and the line
local GUTTER = ICON_SIZE + 4 -- the strip left of a line where the icon sits
local THROTTLE = 0.05

-- Under the mouse: Text > Normal itself.
local function GlyphHover()
	local n = st:Color('text', 'normal')
	return n.r, n.g, n.b
end

-- Its rest: Text > Normal, dimmed, so it doesn't pull the eye off the chat.
local function GlyphRest()
	local n = st:Color('text', 'normal')
	return n.r * 0.6, n.g * 0.6, n.b * 0.6
end

-- The global, read at each call (Core's shim on clients without it).
local function issecretvalue(v) return _G.issecretvalue ~= nil and _G.issecretvalue(v) end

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
	text = text:gsub('|K.-|k', '') -- a Battle.net name's code (its name isn't readable)
	text = text:gsub('|n', ' ')
	text = text:gsub('\1', '|')
	return (text:gsub('^%s+', ''):gsub('%s+$', ''))
end

-- A region's left, right, top and bottom, or nil when it has no rect yet or any
-- edge is a secret value.
local function Rect(region)
	local left, right, top, bottom = region:GetLeft(), region:GetRight(), region:GetTop(), region:GetBottom()
	if not (left and right and top and bottom) then return end
	if issecretvalue(left) or issecretvalue(right) or issecretvalue(top) or issecretvalue(bottom) then return end
	return left, right, top, bottom
end

-- The index of the first shown line holding (x, y), the strip `gutter` left of it
-- included; nil for none. A hidden line (Blizzard hides a line with no message but
-- leaves its old text on it) or one with no readable rect is skipped.
function CHT.LineAt(lines, x, y, gutter)
	for i, line in ipairs(lines) do
		local left, right, top, bottom
		if not line.IsShown or line:IsShown() then left, right, top, bottom = Rect(line) end
		if left and top >= y and y >= bottom and left - gutter <= x and x <= right then
			return i
		end
	end
end

-- The line to give an icon: shown text that isn't faded out and isn't secret.
local function Usable(line)
	if not line or (line.IsShown and not line:IsShown()) then return false end
	local text = line:GetText()
	if type(text) ~= 'string' or issecretvalue(text) or text == '' then return false end
	local alpha = line:GetAlpha()
	return not issecretvalue(alpha) and alpha ~= 0
end

function CHT:EnableCopyLines()
	if self.copyButton then return end

	local button = CreateFrame('Button', 'SaftUIChatCopyButton', UIParent)
	button:SetFrameStrata('HIGH')
	button:SetSize(ICON_SIZE, ICON_SIZE)
	button.icon = button:CreateTexture(nil, 'OVERLAY')
	button.icon:SetAllPoints()
	if st.icons.copy then button.icon:SetTexture(st.icons.copy) end
	button:Hide()
	button:SetScript('OnEnter', function(self)
		if not GameTooltip or GameTooltip:IsForbidden() then return end
		GameTooltip:SetOwner(self, 'ANCHOR_TOP')
		GameTooltip:SetText('Copy message')
		GameTooltip:Show()
	end)
	local function Away(self)
		if GameTooltip and not GameTooltip:IsForbidden() and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
	end
	button:SetScript('OnLeave', Away)
	button:SetScript('OnHide', Away)
	-- The kit's glyph states, after the scripts (a SetScript drops their hooks): dim
	-- at rest, lit under hover and pushed. PaintStates puts the rest color on now.
	st:AddStates(button, 'glyph', { glyph = button.icon, glyphRest = GlyphRest, glyphHover = GlyphHover })
	st:PaintStates(button)
	self.copyButton = button

	-- The line the button is on, read again at click time (a line's text changes as
	-- messages arrive).
	local current
	button:SetScript('OnClick', function()
		if not current then return end
		local text = CHT.PlainText(current:GetText())
		if text and text ~= '' then st:ShowCopyDialog('Copy message', text) end
	end)

	-- Whether another window is over the chat under the mouse (a bag, the map): the
	-- frame under the mouse is then neither the chat window, one of its children (its
	-- click-anywhere button), the copy button nor the world.
	local function Covered(frame, button)
		local focus
		if GetMouseFoci then focus = GetMouseFoci()[1]
		elseif GetMouseFocus then focus = GetMouseFocus() end
		if not focus or focus == WorldFrame or focus == frame or focus == button then return false end
		return not (focus.GetParent and focus:GetParent() == frame)
	end

	local function Hovered()
		for id = 1, NUM_CHAT_WINDOWS or 10 do
			local frame = _G['ChatFrame' .. id]
			if frame and frame:IsShown() and frame.visibleLines then
				local scale = frame:GetEffectiveScale()
				local cx, cy = GetCursorPosition()
				local left, right, top, bottom = Rect(frame)
				if left and not issecretvalue(scale) and not Covered(frame, button) then
					local x, y = cx / scale, cy / scale
					if x >= left - GUTTER and x <= right and y <= top and y >= bottom then
						local index = CHT.LineAt(frame.visibleLines, x, y, GUTTER)
						return index and frame.visibleLines[index]
					end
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
		-- Not once its line is hidden or its chat window is (a tab switch).
		if current and button:IsShown() and button:IsMouseOver() and Usable(current)
			and current:IsVisible() then return end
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
