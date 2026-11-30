-- The Relative toggles of the unit frame pages (UF.ConvertingRelativeToggle,
-- SaftUI-Unitframes/config/config.lua): an aura tab's Relative size beside its
-- Size, and the Relative beside each Width and Height of an element's size
-- line (UF.GenerateRelativeSizeConfigGroup). Switching one converts the number
-- it pairs with so the size on screen stays: frame height 20 and Size 20 is
-- Size 0 with Relative size on, and back. An aura Size is at least 4 in pixels
-- and can be 0 or less as a Relative size; it is a number box beside its
-- Relative size, as each Width and Height is. On a member of a shared profile the
-- converted number is made the unit's own, as an edit of it is; All units,
-- which has no frame, only switches.
--
-- The world is page_world.lua's: the real options tree, model and defaults.
local PW = load_test_file('unitframes/page_world.lua').world()
local st, OM, UF = PW.st, PW.OM, PW.UF

local function RowAt(root, path)
	local group = { args = root }
	for _, key in ipairs(path) do group = OM.SubOption(group, key) end
	return { option = group, path = path, type = group.type, key = path[#path] }
end

local function Root() return { Unitframes = UF:GetConfigTable() } end

local function Debuffs(root, key) return RowAt(root, { 'Unitframes', 'target', 'Auras', 'Debuffs', 'buttons', key }) end

test('an aura Relative size converts its Size both ways, so the buttons keep their size', function()
	local root = Root()
	local P = UF:GetProfileConfig()
	P.target.height = 20
	P.target.debuffs.relative_size, P.target.debuffs.size = false, 20
	check(OM.WriteValue(root, Debuffs(root, 'relative_size'), true), 'Relative size on')
	eq(P.target.debuffs.relative_size, true, 'it is on')
	eq(P.target.debuffs.size, 0, 'Size 20 on a 20 tall frame is 0 relative')
	check(OM.WriteValue(root, Debuffs(root, 'relative_size'), false), 'Relative size off')
	eq(P.target.debuffs.size, 20, 'and 20 pixels again')
	P.target.debuffs.size = 12
	check(OM.WriteValue(root, Debuffs(root, 'relative_size'), true), 'on again')
	eq(P.target.debuffs.size, -8, 'a smaller button is a negative Relative size')
	-- Setting it to what it is already changes nothing.
	check(OM.WriteValue(root, Debuffs(root, 'relative_size'), true), 'on, while on')
	eq(P.target.debuffs.size, -8, 'no second conversion')
	P.target.debuffs.size = -30
	check(OM.WriteValue(root, Debuffs(root, 'relative_size'), false), 'off from a size past nothing')
	eq(P.target.debuffs.size, 4, 'kept at the least pixel Size, 4')
	eq(#take_errors(), 0, 'no error')
end)

test('an aura Size can be 0 or less only as a Relative size', function()
	local root = Root()
	local P = UF:GetProfileConfig()
	local size = Debuffs(root, 'size')
	eq(size.option.type, 'input', 'a number box, as Width and Height are')
	P.target.debuffs.relative_size, P.target.debuffs.size = true, 0
	check(OM.WriteValue(root, size, '-8'), 'Relative: -8 is taken')
	eq(P.target.debuffs.size, -8, '-8 saved')
	check(OM.WriteValue(root, size, '0'), 'Relative: 0 is taken')
	eq(P.target.debuffs.size, 0, '0 saved')
	P.target.debuffs.relative_size, P.target.debuffs.size = false, 20
	local ok = OM.WriteValue(root, size, '0')
	check(not ok, 'in pixels, 0 is refused')
	eq(P.target.debuffs.size, 20, 'and not saved')
	check(OM.WriteValue(root, size, '4'), 'in pixels, 4 is taken')
	eq(P.target.debuffs.size, 4, '4 saved')
	take_errors()
end)

test("a bar's Width and Height Relative convert their number, as text in the box", function()
	local root = Root()
	local P = UF:GetProfileConfig()
	P.player.width, P.player.height = 200, 30
	local health = P.player.health
	health.relative_width, health.width = false, 200
	health.relative_height, health.height = false, 22
	local function Row(key) return RowAt(root, { 'Unitframes', 'player', 'Health', 'size', key }) end
	check(OM.WriteValue(root, Row('relative_width'), true), 'Relative width on')
	eq(health.width, 0, 'as wide as the frame: 0')
	check(OM.WriteValue(root, Row('relative_height'), true), 'Relative height on')
	eq(health.height, -8, '8 shorter than the frame: -8')
	check(OM.WriteValue(root, Row('height'), '-6'), 'a negative height typed in the box is taken')
	eq(health.height, -6, '-6 saved')
	check(OM.WriteValue(root, Row('relative_height'), false), 'Relative height off')
	eq(health.height, 24, '24 pixels')
	check(OM.WriteValue(root, Row('relative_width'), false), 'Relative width off')
	eq(health.width, 200, '200 pixels')
	eq(#take_errors(), 0, 'no error')
end)

test("the castbar's icon and the class power line convert by the unit frame's size too", function()
	local root = Root()
	local P = UF:GetProfileConfig()
	P.player.height = 30
	local icon = P.player.castbar.icon
	icon.relative_height, icon.height = false, 30
	check(OM.WriteValue(root, RowAt(root, { 'Unitframes', 'player', 'Castbar', 'icon', 'size', 'relative_height' }), true), 'icon Relative height on')
	eq(icon.height, 0, 'icon: 0')
	local item = UF:GetConfigTable().args.player.args.general.args.parts.args.classpower
	local menuRoot = OM.MenuRoot(item)
	local row = RowAt(menuRoot, { OM.MENU_KEY, 'size', 'relative_height' })
	P.player.classpower.relative_height, P.player.classpower.height = false, 10
	check(OM.WriteValue(menuRoot, row, true), "class power's Relative height on, from its menu")
	eq(P.player.classpower.height, -20, 'class power: -20')
	eq(#take_errors(), 0, 'no error')
end)

test('Size and Relative size share a line on the aura tabs', function()
	local view = OM.BuildView(Root(), 'Unitframes', { pick = 'target', tab = 'Auras', subtab = 'Debuffs' })
	local found
	for _, section in ipairs(view.sections) do
		if section.title == 'Buttons' then
			local placed, lines = {}, {}
			for _, p in ipairs(st.OptionsBody.LayoutRows(section.rows)) do
				placed[p.row.key] = p
				lines[#lines + 1] = ('%s:%s %s%s y%d'):format(p.row.key, p.row.size, tostring(p.col), p.quarter and ('/' .. p.quarter) or '', p.y)
			end
			found = table.concat(lines, ', ')
			check(placed.size and placed.relative_size and placed.size.y == placed.relative_size.y,
				'Size and Relative size on one line: ' .. found)
		end
	end
	check(found ~= nil, 'the Buttons section was found')
end)

-- Shared settings: the converted Size is the unit's own, as an edit of it would be; All units only switches.
test("on a shared profile a member's switch makes its Size its own too; All units' only switches", function()
	UF:PrepareShared()
	assert(UF:SharedReady(), 'the profile did not convert')
	local root = Root()
	local P = UF:GetProfileConfig()
	P.target.height = 20
	P.target.debuffs.relative_size, P.target.debuffs.size = false, 20
	local sizeKey, relativeKey
	for _, entry in ipairs(UF.SHARED) do
		local path = table.concat(entry.paths[1], '.')
		if path == 'debuffs.size' then sizeKey = entry.key end
		if path == 'debuffs.relative_size' then relativeKey = entry.key end
	end
	check(sizeKey and relativeKey, 'both are shared settings')
	check(OM.WriteValue(root, Debuffs(root, 'relative_size'), true), 'target: Relative size on')
	eq(P.target.debuffs.size, 0, 'target: converted')
	check(UF:IsOwn('target', relativeKey), 'target owns Relative size')
	check(UF:IsOwn('target', sizeKey), 'and Size')
	local all = rawget(P, 'all')
	all.debuffs.relative_size, all.debuffs.size = false, 17
	local allRow = RowAt(root, { 'Unitframes', 'all', 'Auras', 'Debuffs', 'buttons', 'relative_size' })
	check(allRow.option and allRow.option.type == 'toggle', "All units' Relative size row")
	check(OM.WriteValue(root, allRow, true), 'All units: on')
	eq(all.debuffs.relative_size, true, 'All units: switched')
	eq(all.debuffs.size, 17, 'All units: Size kept, it has no frame to convert by')
	eq(#take_errors(), 0, 'no error')
end)

-- A Relative and its number mean nothing apart, so the share actions take both (UF.SharedPartner).
test("a share action on a Relative takes its number with it, and the other way", function()
	assert(UF:SharedReady(), 'still converted from the case before')
	local root = Root()
	local P = UF:GetProfileConfig()
	local all = rawget(P, 'all')
	eq(UF.SharedPartner('debuffs.relative_size'), 'debuffs.size', 'Relative size pairs with Size')
	eq(UF.SharedPartner('debuffs.size'), 'debuffs.relative_size', 'and back')
	eq(UF.SharedPartner('health.relative_height'), 'health.height', 'a bar\'s Relative height with its Height')
	eq(UF.SharedPartner('debuffs.max'), nil, 'Max has none')
	-- Reset (follow All units) on Relative size: Size follows too, so the buttons are All units' size.
	all.debuffs.relative_size, all.debuffs.size = false, 24
	UF:FollowAll('target', 'debuffs.relative_size')
	UF:FollowAll('target', 'debuffs.size')
	P.target.height = 30
	check(OM.WriteValue(root, Debuffs(root, 'relative_size'), true), 'target: Relative size on')
	eq(P.target.debuffs.size, -6, 'target: 24 on a 30 tall frame is -6')
	UF:FollowAll('target', 'debuffs.relative_size')
	eq(P.target.debuffs.relative_size, false, 'reset: Relative size follows All units')
	eq(P.target.debuffs.size, 24, 'and so does Size, not left at -6')
	check(not UF:IsOwn('target', 'debuffs.size'), 'Size follows again')
	-- Apply to: the pair goes to the targets.
	P.target.debuffs.relative_size, P.target.debuffs.size = true, 0
	UF:OwnShared('target', 'debuffs.relative_size')
	UF:OwnShared('target', 'debuffs.size')
	UF:ApplyTo('target', 'debuffs.relative_size', { 'focus' })
	eq(P.focus.debuffs.relative_size, true, 'focus: Relative size applied')
	eq(P.focus.debuffs.size, 0, 'focus: with its Size')
	UF:ApplyToAll('target', 'debuffs.relative_size')
	eq(all.debuffs.relative_size, true, 'All units: Relative size from target')
	eq(all.debuffs.size, 0, 'All units: with its Size')
	eq(#take_errors(), 0, 'no error')
end)
