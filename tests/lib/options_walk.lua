-- Walking SaftUI's /sui option tables, for the tests that check every option
-- of a tree. Not a test (no _test suffix), so the runner doesn't run it. A
-- test loads it with load_test_file('lib/options_walk.lua'), which defines:
--
--   each_option(tree, fn)  calls fn(option, path) for every option under tree
--                          (a group: its args, their args, ...), groups
--                          included, in key order, and an option's menu (an
--                          item's or a color row's, a group) after it, with its options: the
--                          menu's path goes on through the item's key and
--                          'menu' ({ ..., 'hotkey', 'menu', 'size' }). path is
--                          the list of keys from tree down to the option.
--   ace_ready(tree)        a copy of tree that AceConfigRegistry-3.0's
--                          validator can check: SaftUI's own fields
--                          (category, size, target, nameKey, pickerLabel,
--                          align, disabledDesc, justifyH, fill, footer,
--                          share, menu, menuTitle, summary, mirrorOf, default,
--                          pickerControl, reserveBox, toggle, faceOnly,
--                          fontFields, saved, noReset, preview,
--                          applyOnRelease) are left off
--                          every option, and the options of SaftUI's own types
--                          (SAFTUI_TYPES) are left out. AceConfig knows neither, so
--                          its validator rejects them; everything else in the
--                          tree is AceConfig's, so it checks the rest. The
--                          copy is of the options and their args, all the way
--                          down; other members (values, handlers, functions)
--                          are shared, and tree itself is untouched.
--   SAFTUI_TYPES           SaftUI's own option types, which only its options
--                          window draws: position, item (optionsitem.lua), font
--                          (optionsfont.lua), statepreview (the Accent menu's strip,
--                          optionspreview.lua), and the types the bags define with W.Define
--                          (optionswidgets.lua).

local SAFTUI_FIELDS = {
	category = true, size = true, target = true, nameKey = true, pickerLabel = true, align = true,
	disabledDesc = true, justifyH = true, fill = true, footer = true, share = true, menu = true, menuTitle = true,
	summary = true, mirrorOf = true, selectWidth = true,
	default = true, pickerControl = true, pickerBand = true, reserveBox = true, searchText = true, toggle = true,
	faceOnly = true, fontFields = true, saved = true, noReset = true, preview = true, applyOnRelease = true, writesSibling = true,
}

SAFTUI_TYPES = { position = true, item = true, font = true, statepreview = true, bagcategories = true, bagrule = true, bagitems = true }

local function SortedKeys(args)
	local keys = {}
	for key in pairs(args) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	return keys
end

local function Walk(group, fn, path)
	if type(group.args) ~= 'table' then return end
	for _, key in ipairs(SortedKeys(group.args)) do
		local option = group.args[key]
		local childPath = {}
		for i, k in ipairs(path) do childPath[i] = k end
		childPath[#childPath + 1] = key
		fn(option, childPath)
		if type(option) == 'table' and option.type == 'group' then
			Walk(option, fn, childPath)
		end
		-- An item's menu: a group of its own, under the item's key and 'menu'.
		if type(option) == 'table' and type(option.menu) == 'table' then
			local menuPath = {}
			for i, k in ipairs(childPath) do menuPath[i] = k end
			menuPath[#menuPath + 1] = 'menu'
			fn(option.menu, menuPath)
			Walk(option.menu, fn, menuPath)
		end
	end
end

function each_option(tree, fn)
	Walk(tree, fn, {})
end

function ace_ready(tree)
	local copy = {}
	for key, value in pairs(tree) do
		if not SAFTUI_FIELDS[key] then copy[key] = value end
	end
	if type(tree.args) == 'table' then
		copy.args = {}
		for key, option in pairs(tree.args) do
			if type(option) ~= 'table' then
				copy.args[key] = option -- malformed: left for the validator to report
			elseif not SAFTUI_TYPES[option.type] then
				copy.args[key] = ace_ready(option)
			end
		end
	end
	return copy
end
