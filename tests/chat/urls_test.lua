-- Chat's clickable URLs (SaftUI-Chat/urls.lua): URLs in a message become
-- addon:SaftUI:url links through a message event filter, and a click on one
-- opens the copy dialog.
--
-- Real: SaftUI-Chat's config.lua, chatframe.lua (the module) and urls.lua, Core's helpers.
-- Stand-in: st:ShowCopyDialog (Core's, tested in tests/core/copy_dialog_test.lua;
-- here it records its calls), ChatFrameUtil's message event filter registry
-- (Blizzard_ChatFrameBase/Shared/ChatFrameFilters.lua: AddMessageEventFilter
-- adds a callback once per event) and EventRegistry (tests/wow/blizzard.lua).
load_core_helpers()
load_saftui('SaftUI-Chat/config.lua')
apply_defaults()
load_saftui('SaftUI-Chat/chatframe.lua') -- makes the Chat module

local st = SaftUI
local CHT = st:GetModule('Chat')
st:BindModuleConfig(CHT, 'chat')

local shown = {}
function st:ShowCopyDialog(title, text) shown[#shown + 1] = { title = title, text = text } end

-- ChatFrameUtil.AddMessageEventFilter: a callback is added once per event.
local filters = {}
ChatFrameUtil = ChatFrameUtil or {}
function ChatFrameUtil.AddMessageEventFilter(event, callback)
	filters[event] = filters[event] or {}
	for _, f in ipairs(filters[event]) do if f == callback then return end end
	table.insert(filters[event], callback)
end
-- Retail's old global must not be needed when ChatFrameUtil has the function.
ChatFrame_AddMessageEventFilter = function() error('the old global was used') end

load_saftui('SaftUI-Chat/urls.lua')

local function link(url) return '|cff00adef|Haddon:SaftUI:url:' .. url .. '|h[' .. url .. ']|h|r' end

test("a URL with a scheme, path and query becomes a link", function()
	eq(CHT.Linkify('see https://example.com/a/b?x=1&y=2#top now'), 'see ' .. link('https://example.com/a/b?x=1&y=2#top') .. ' now')
	eq(CHT.Linkify('http://example.com'), link('http://example.com'))
end)

test("www. and bare host.tld URLs", function()
	eq(CHT.Linkify('www.wowhead.com/item=1'), link('www.wowhead.com/item=1'))
	eq(CHT.Linkify('join discord.gg/abc'), 'join ' .. link('discord.gg/abc'))
	eq(CHT.Linkify('wowhead.com'), link('wowhead.com'))
	eq(CHT.Linkify('Example.COM/x'), link('Example.COM/x'))
	eq(CHT.Linkify('example.com:8080/x'), link('example.com:8080/x'))
end)

test("two URLs in one message", function()
	eq(CHT.Linkify('a.com and www.b.org'), link('a.com') .. ' and ' .. link('www.b.org'))
end)

test("trailing punctuation is left out of the URL", function()
	eq(CHT.Linkify('go to wowhead.com.'), 'go to ' .. link('wowhead.com') .. '.')
	eq(CHT.Linkify('(see https://x.com/a)'), '(see ' .. link('https://x.com/a') .. ')')
	eq(CHT.Linkify('really https://x.com/a?!'), 'really ' .. link('https://x.com/a') .. '?!')
	eq(CHT.Linkify('https://x.com/a;'), link('https://x.com/a') .. ';')
	eq(CHT.Linkify('https://x.com/a,'), link('https://x.com/a') .. ',')
end)

test("no false positives", function()
	for _, s in ipairs({ 'e.g. this', 'i.e. that', '1.5 gold', 'Mr.Smith said', 'hello', 'a@b.com', 'file.txt', '...', 'x.y' }) do
		eq(CHT.Linkify(s), s, s)
	end
end)

test("a pipe ends a URL", function()
	eq(CHT.Linkify('|cffff0000https://x.com/a|r tail'), '|cffff0000' .. link('https://x.com/a') .. '|r tail')
end)

test("text inside an existing hyperlink is left alone", function()
	local item = '|cff0070dd|Hitem:19019::::::::|h[www.x.com]|h|r'
	eq(CHT.Linkify(item), item)
	eq(CHT.Linkify(item .. ' and www.y.com'), item .. ' and ' .. link('www.y.com'))
	eq(CHT.Linkify('www.y.com ' .. item), link('www.y.com') .. ' ' .. item)
	local url = '|Hplayer:Name-Realm:1|h[https://z.com]|h'
	eq(CHT.Linkify(url), url)
end)

test("a non-string or secret value comes back unchanged", function()
	eq(CHT.Linkify(nil), nil)
	eq(CHT.Linkify(5), 5)
	local secret = newproxy(false)
	local real = issecretvalue
	issecretvalue = function(v) return v == secret or real(v) end
	local ok, got = pcall(CHT.Linkify, secret)
	issecretvalue = real
	check(ok, 'no error: ' .. tostring(got))
	check(got == secret, 'the same value')
end)

test("URLFromLink", function()
	eq(CHT.URLFromLink('addon:SaftUI:url:https://x.com/a:b'), 'https://x.com/a:b')
	eq(CHT.URLFromLink('addon:Other:url:https://x.com'), nil)
	eq(CHT.URLFromLink('item:1:2'), nil)
	eq(CHT.URLFromLink(nil), nil)
	eq(CHT.URLFromLink('addon:SaftUI:url:'), nil)
end)

local events = { 'CHAT_MSG_SAY', 'CHAT_MSG_YELL', 'CHAT_MSG_EMOTE', 'CHAT_MSG_WHISPER', 'CHAT_MSG_WHISPER_INFORM',
	'CHAT_MSG_BN_WHISPER', 'CHAT_MSG_BN_WHISPER_INFORM', 'CHAT_MSG_GUILD', 'CHAT_MSG_OFFICER', 'CHAT_MSG_PARTY',
	'CHAT_MSG_PARTY_LEADER', 'CHAT_MSG_RAID', 'CHAT_MSG_RAID_LEADER', 'CHAT_MSG_RAID_WARNING',
	'CHAT_MSG_INSTANCE_CHAT', 'CHAT_MSG_INSTANCE_CHAT_LEADER', 'CHAT_MSG_CHANNEL', 'CHAT_MSG_COMMUNITIES_CHANNEL',
	'CHAT_MSG_BN_INLINE_TOAST_BROADCAST' }

test("EnableURLs adds one filter to every event, once however often it is called", function()
	CHT:EnableURLs()
	CHT:EnableURLs()
	local f
	for _, e in ipairs(events) do
		eq(#(filters[e] or {}), 1, e)
		f = f or filters[e][1]
		check(filters[e][1] == f, e .. ': the same function')
	end
end)

test("the filter", function()
	CHT:EnableURLs()
	local f = filters.CHAT_MSG_SAY[1]
	st.config.profile.chat.copy.urls = true
	local r = { f('frame', 'CHAT_MSG_SAY', 'see x.com', 'Sender', 'extra') }
	eq(r[1], false); eq(r[2], 'see ' .. link('x.com')); eq(r[3], 'Sender'); eq(r[4], 'extra')
	r = { f('frame', 'CHAT_MSG_SAY', 'plain', 'Sender') }
	eq(#r, 1); eq(r[1], false)
	r = { f('frame', 'CHAT_MSG_SAY', nil, 'Sender') }
	eq(#r, 1); eq(r[1], false)
	local secret = newproxy(false)
	local real = issecretvalue
	issecretvalue = function(v) return v == secret or real(v) end
	local ok, got = pcall(f, 'frame', 'CHAT_MSG_SAY', secret)
	issecretvalue = real
	check(ok and got == false, 'secret passes through')
	st.config.profile.chat.copy.urls = false
	r = { f('frame', 'CHAT_MSG_SAY', 'see x.com', 'Sender') }
	st.config.profile.chat.copy.urls = true
	eq(#r, 1); eq(r[1], false)
end)

test("a click on a SaftUI url link opens the dialog, any other link does not", function()
	CHT:EnableURLs()
	CHT:EnableURLs()
	shown = {}
	EventRegistry:TriggerEvent('SetItemRef', 'addon:SaftUI:url:https://x.com', 'text', 'LeftButton', {})
	eq(#shown, 1); eq(shown[1].title, 'Copy link'); eq(shown[1].text, 'https://x.com')
	EventRegistry:TriggerEvent('SetItemRef', 'addon:Other:thing', 'text', 'LeftButton', {})
	EventRegistry:TriggerEvent('SetItemRef', 'addon:SaftUI:other', 'text', 'LeftButton', {})
	eq(#shown, 1)
end)

test("without ChatFrameUtil the old global is used", function()
	local got = {}
	local saved = ChatFrameUtil
	ChatFrameUtil = nil
	ChatFrame_AddMessageEventFilter = function(e, cb) got[e] = cb end
	CHT.urlsEnabled = nil
	local ok, err = pcall(CHT.EnableURLs, CHT)
	ChatFrameUtil = saved
	check(ok, tostring(err))
	check(type(got.CHAT_MSG_SAY) == 'function', 'registered')
end)

test("short TLDs that are also words need a path; quotes and brackets stay outside", function()
	for _, s in ipairs({ 'see you.me', 'Thanks.Me', 'name.de', '1.5.co', 'go.be' }) do
		eq(CHT.Linkify(s), s, s)
	end
	eq(CHT.Linkify('watch youtu.be/abc'), 'watch ' .. link('youtu.be/abc'))
	eq(CHT.Linkify('"https://x.com/a"'), '"' .. link('https://x.com/a') .. '"')
	eq(CHT.Linkify('<https://x.com/a>'), '<' .. link('https://x.com/a') .. '>')
	eq(CHT.Linkify('"www.x.com"'), '"' .. link('www.x.com') .. '"')
	eq(CHT.Linkify('a|nwww.x.com'), 'a|n' .. link('www.x.com'))
end)

test("a host starting with a digit", function()
	eq(CHT.Linkify('9gag.com'), link('9gag.com'))
end)
