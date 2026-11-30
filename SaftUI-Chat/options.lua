local st = SaftUI
local CHT = st:GetModule('Chat')

local generators = st.Config.generators

-- Blizzard's own minimum chat size. A whole number at least this big is required:
-- the text box would otherwise accept 0, negatives or text like "12abc", and a
-- non-numeric size silently turns off SaftUI's sizing.
local MIN_WIDTH, MIN_HEIGHT = 250, 120
local NO_SIZE_DEFAULT = "Blizzard's chat frame's size, taken on first load: there is no default."

local function SizeInput(option, minimum)
	option.pattern = nil
	option.noReset = NO_SIZE_DEFAULT
	option.validate = function(_, value)
		local number = tonumber(value)
		if not (value and value:match('^%s*%d+%s*$') and number and number >= minimum) then
			return ('Enter a whole number of at least %d.'):format(minimum)
		end
		return true
	end
	return option
end

-- The chat section in the /sui tree. Clicking the chat frame in edit mode selects its
-- General group (the mover's configPath). Absent until the chat frame is taken over.
function CHT:GetConfigTable()
	if not self.holder then return end

	-- Getters and setters go through self.config, which a profile change re-points at
	-- the new profile's table.
	--
	-- The position is applied to the holder and copied to ChatFrame1 (PlaceChatFrame), so
	-- the relative frame is validated against both: ValidateAnchor rejects anchoring
	-- either to itself, to its children and to anything anchored back to it (e.g.
	-- ChatFrame1's tabs, edit box and docked chat windows).
	local position = generators.position(1000, true,
		function(key) return self.config.position[key] end,
		function(key, value)
			self.config.position[key] = value
			self:ApplyHolder()
		end,
		self.holder
	)
	local validateForHolder = position.validate
	position.validate = function(info, part, value)
		if part == 'frame' then
			local ok, err = st:ValidateAnchor(ChatFrame1, value)
			if not ok then return err end
		end
		return validateForHolder(info, part, value)
	end

	local font = generators.font(4, 'The font of the chat text and the edit box.',
		{ fields = { 'font_size', 'font_outline', 'shadow_x', 'shadow_y' } }) -- chat keeps Blizzard's line spacing

	return {
		name = 'Chat',
		type = 'group',
		category = 'Frames', -- the /sui sidebar's group (optionslayout.lua)
		childGroups = 'tab',
		args = {
			general = {
				name = 'General',
				type = 'group',
				order = 1,
				get = function(info) return self.config[info[#info]] end,
				saved = st.Config.SavedIn('chat'),
				set = function(info, value)
					local key = info[#info]
					self.config[key] = value
					if key == 'width' or key == 'height' then
						-- A profile without a size yet takes the other one from the chat frame.
						self:CaptureSize(true)
						self:ApplyHolder()
					else
						self:ApplyAppearance()
					end
				end,
				args = {
					-- Text boxes; the size is rounded to the pixel when it's applied.
					width = SizeInput(generators.width(1, 'How wide the chat window is, in pixels. At least 250.'), MIN_WIDTH),
					height = SizeInput(generators.height(2, 'How tall the chat window is, in pixels. At least 120.'), MIN_HEIGHT),
					theme = generators.theme(3, 'The border and background of the chat window and its edit box.'),
					background = generators.background(3.5),
					font = font,
					padding = generators.range(6, 'Padding', 0, 30, 1,
						'How far the chat background extends past the chat text.'),
					editbox_height = {
						order = 7,
						name = 'Edit box height',
						desc = 'How tall the box you type chat messages in is.',
						type = 'range',
						min = 15,
						max = 60,
						step = 1,
						saved = st.Config.SavedAt('chat', 'editbox', 'height'),
						get = function() return self.config.editbox.height end,
						set = function(_, value)
							self.config.editbox.height = value
							self:ApplyAppearance()
						end,
					},
					tabs_fade = {
						order = 8,
						name = 'Fade tabs',
						desc = 'Let the chat tabs fade out. Turning it on lets them fade from the next time you hover the chat.',
						type = 'toggle',
						saved = st.Config.SavedAt('chat', 'tabs', 'fade'),
						get = function() return self.config.tabs.fade end,
						set = function(_, value)
							self.config.tabs.fade = value
							self:ApplyTabFading()
						end,
					},
					copy_lines = {
						order = 9,
						name = 'Copy button',
						desc = 'Show a copy icon beside the chat line under the mouse. Clicking it opens the line in a box you can copy from with Ctrl+C.',
						type = 'toggle',
						saved = st.Config.SavedAt('chat', 'copy', 'lines'),
						get = function() return self.config.copy.lines end,
						set = function(_, value) self.config.copy.lines = value end,
					},
					copy_urls = {
						order = 10,
						name = 'Clickable links',
						desc = 'Make web addresses in chat clickable. Clicking one opens it in a box you can copy from with Ctrl+C. Applies to new messages.',
						type = 'toggle',
						saved = st.Config.SavedAt('chat', 'copy', 'urls'),
						get = function() return self.config.copy.urls end,
						set = function(_, value) self.config.copy.urls = value end,
					},
					position = position, -- last
				},
			},
		},
	}
end
