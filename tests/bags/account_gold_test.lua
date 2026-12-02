-- The bag footer's gold tooltip (SaftUI-Bags/container.lua): every character on
-- the account is recorded in global.gold.characters by its GUID, so characters
-- that share a name, or whose realm WoW Forever names '' or 'PvP', are all in
-- the list; INV.GoldRows tells same-named characters apart by realm, else level.
local H = load_test_file('bags/container_helpers.lua')

local function tooltip()
	local lines, order = {}, {}
	_G.GameTooltip = _G.GameTooltip or CreateFrame('Frame', 'GameTooltip', UIParent)
	for _, method in ipairs({ 'SetOwner', 'ClearAllPoints', 'SetPoint', 'ClearLines', 'AddLine', 'Show' }) do
		GameTooltip[method] = function() end
	end
	GameTooltip.AddDoubleLine = function(_, left, right) lines[left] = right; order[#order + 1] = left end
	SaftUI.StringFormat = { GoldFormat = function(_, money) return 'gold ' .. money end }
	return lines, order
end

test('GoldRows: the most gold first, a shared name told apart by realm', function()
	local INV = H.views_world('forever')
	local rows = INV.GoldRows({
		a = { name = 'Saft', realm = 'Stormsong', gold = 10, class = 'SHAMAN', level = 30 },
		b = { name = 'Saft', realm = 'Stormfang', gold = 50, class = 'PALADIN', level = 12 },
		c = { name = 'Other', realm = 'Stormsong', gold = 5, class = 'MAGE', level = 1 },
	})
	eq(#rows, 3, 'every character')
	eq(rows[1].label, 'Saft - Stormfang', 'the richest first, with its realm')
	eq(rows[2].label, 'Saft - Stormsong', 'the other Saft, with its realm')
	eq(rows[3].label, 'Other', 'a unique name stays bare')
end)

test('GoldRows: a shared name with no realm to tell is told by level', function()
	local INV = H.views_world('forever')
	local rows = INV.GoldRows({
		a = { name = 'Saft', realm = 'PvP', gold = 10, level = 30 },
		b = { name = 'Saft', realm = 'PvP', gold = 20, level = 12 },
	})
	eq(rows[1].label, 'Saft (12)', 'by level')
	eq(rows[2].label, 'Saft (30)', 'by level')
end)

test('the tooltip lists the other characters on the account and their total', function()
	local INV = H.views_world('forever')
	SaftUI.config.global = SaftUI.config.global or {}
	SaftUI.config.global.gold = { characters = {
		['Player-1-OLD'] = { name = 'Alt', realm = 'Bankerton', gold = 1000, class = 'PALADIN', level = 20 },
	} }
	_G.UnitGUID = function() return 'Player-1-ME' end
	_G.GetMoney = function() return 307670 end
	INV:RecordGold(307670)
	local lines, order = tooltip()
	INV.HasWarbandBank = function() return false end
	INV.GetVendorItems = function() return {}, 0 end
	INV:DisplayServerGold()
	eq(lines['Alt'], 'gold 1000', 'the other character, from an earlier login')
	eq(order[1], UnitName('player'), 'the richest first')
	eq(lines[UnitName('player')], 'gold 307670', 'this character')
	eq(lines['Total'], 'gold 308670', 'both in the total')
end)

test('RecordGold updates the same entry on every change', function()
	local INV = H.views_world('forever')
	SaftUI.config.global = SaftUI.config.global or {}
	SaftUI.config.global.gold = nil
	_G.UnitGUID = function() return 'Player-1-ME' end
	INV:RecordGold(5)
	INV:RecordGold(7)
	local n = 0
	for _ in pairs(SaftUI.config.global.gold.characters) do n = n + 1 end
	eq(n, 1, 'one entry')
	eq(SaftUI.config.global.gold.characters['Player-1-ME'].gold, 7, 'the last amount')
end)

test('GoldRows: a realm type such as PvP is no realm', function()
	local INV = H.views_world('forever')
	local rows = INV.GoldRows({
		a = { name = 'Saft', realm = 'PvP', gold = 10, level = 30 },
		b = { name = 'Saft', realm = 'PvE', gold = 20, level = 12 },
	})
	eq(rows[1].label, 'Saft (12)', 'by level, not PvE')
	eq(rows[2].label, 'Saft (30)', 'by level, not PvP')
end)

test('RecordGold saves nothing without a GUID', function()
	local INV = H.views_world('forever')
	SaftUI.config.global = SaftUI.config.global or {}
	SaftUI.config.global.gold = nil
	_G.UnitGUID = function() return nil end
	INV:RecordGold(5)
	eq(SaftUI.config.global.gold, nil, 'nothing recorded')
end)
