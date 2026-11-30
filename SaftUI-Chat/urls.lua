local st = SaftUI
local CHT = st:GetModule('Chat')

-- Clickable URLs. A message event filter turns each URL in a chat message into
-- an addon hyperlink; a click on one opens the copy dialog with the URL.
-- Blizzard routes an `addon:` link to EventRegistry's "SetItemRef" event
-- (LinkTypes.AddOn, Blizzard_UIPanels_Game/Shared/ItemRefHandlersShared.lua),
-- where SaftUI listens; nothing of Blizzard's is hooked or written to
-- (.agents/taint.md).

local LINK_PREFIX = 'addon:SaftUI:url:'

-- The top-level domains a bare `host.tld` counts as a URL for. The short ones that
-- are also words or typos ("see you.me", "name.de") need a path after them.
local TLDS, PATH_TLDS = {}, {}
for tld in ('com net org gg io tv app dev'):gmatch('%a+') do TLDS[tld] = true end
for tld in ('be co us uk de gl ly me'):gmatch('%a+') do PATH_TLDS[tld] = true end

-- Leading and trailing characters that belong to the sentence, not the URL.
local LEADING = '[%(%[<"\']'
local TRAILING = '[%.,!%?;:%)"\'>%]]'

-- Whether a token (no spaces or pipes, already trimmed) is a URL.
local function IsURL(token)
	if token:find('^%a[%w+.-]*://%S') then return true end
	local host, rest = token:match('^([^/?#:]+)(.*)$')
	if not host then return false end
	if host:lower():find('^www%.[%w-]+%.[%w.-]') and host:find('^[%w.-]+$') then
		return rest == '' or rest:find('^[/?#]') ~= nil or rest:find('^:%d') ~= nil
	end
	if not host:find('^[%w-]+%.[%w.-]+$') or host:find('%.%.') or host:find('[.-]$') then return false end
	local tld = host:match('%.([%w-]+)$'):lower()
	if PATH_TLDS[tld] then return rest:find('^/.') ~= nil end
	if not TLDS[tld] or host:find('^%d') then return false end
	return rest == '' or rest:find('^[/?#]') ~= nil or rest:find('^:%d') ~= nil
end

local function LinkOf(url)
	return '|cff00adef|Haddon:SaftUI:url:' .. url .. '|h[' .. url .. ']|h|r'
end

-- One run of text with no escapes in it, each URL in it made a link.
local function LinkifyRun(text)
	return (text:gsub('[^%s|]+', function(token)
		local lead = token:match('^' .. LEADING .. '*')
		local body = token:sub(#lead + 1)
		local tail = ''
		while body ~= '' and body:find(TRAILING .. '$') do
			tail = body:sub(-1) .. tail
			body = body:sub(1, -2)
		end
		if body == '' or not IsURL(body) then return nil end
		return lead .. LinkOf(body) .. tail
	end))
end

-- The escape sequence (color, texture, atlas, literal pipe) that starts at a
-- pipe, else just the pipe: a URL never runs across one.
local function EscapeAt(text, pos)
	for _, pattern in ipairs({ '^|c%x%x%x%x%x%x%x%x', '^|cn[^:|]*:', '^|r', '^|T.-|t', '^|A.-|a', '^|n', '^||' }) do
		local _, last = text:find(pattern, pos)
		if last then return last end
	end
	return pos
end

-- The text between hyperlinks: its escapes copied through, each URL in the
-- runs between them made a link.
local function LinkifyGap(text)
	local out, pos = {}, 1
	while pos <= #text do
		local bar = text:find('|', pos, true)
		if not bar then
			out[#out + 1] = LinkifyRun(text:sub(pos))
			break
		end
		out[#out + 1] = LinkifyRun(text:sub(pos, bar - 1))
		local last = EscapeAt(text, bar)
		out[#out + 1] = text:sub(bar, last)
		pos = last + 1
	end
	return table.concat(out)
end

-- msg with each URL outside an existing hyperlink made a link. Anything that
-- isn't a plain string (nil, a secret value) comes back as it was.
function CHT.Linkify(msg)
	if issecretvalue(msg) or type(msg) ~= 'string' then return msg end
	if not msg:find('.', 1, true) then return msg end
	local out, pos = {}, 1
	while true do
		-- |Hlink|hshown|h: the whole span is copied through untouched.
		local from = msg:find('|H', pos, true)
		local dataEnd = from and select(2, msg:find('|h', from + 2, true))
		local textEnd = dataEnd and select(2, msg:find('|h', dataEnd + 1, true))
		if not textEnd then
			out[#out + 1] = LinkifyGap(msg:sub(pos))
			break
		end
		out[#out + 1] = LinkifyGap(msg:sub(pos, from - 1))
		out[#out + 1] = msg:sub(from, textEnd)
		pos = textEnd + 1
	end
	return table.concat(out)
end

-- The URL of an addon:SaftUI:url:<url> link, else nil.
function CHT.URLFromLink(link)
	if issecretvalue(link) or type(link) ~= 'string' then return nil end
	if link:sub(1, #LINK_PREFIX) ~= LINK_PREFIX or #link == #LINK_PREFIX then return nil end
	return link:sub(#LINK_PREFIX + 1)
end

local EVENTS = {
	'CHAT_MSG_SAY', 'CHAT_MSG_YELL', 'CHAT_MSG_EMOTE', 'CHAT_MSG_WHISPER', 'CHAT_MSG_WHISPER_INFORM',
	'CHAT_MSG_BN_WHISPER', 'CHAT_MSG_BN_WHISPER_INFORM', 'CHAT_MSG_GUILD', 'CHAT_MSG_OFFICER',
	'CHAT_MSG_PARTY', 'CHAT_MSG_PARTY_LEADER', 'CHAT_MSG_RAID', 'CHAT_MSG_RAID_LEADER',
	'CHAT_MSG_RAID_WARNING', 'CHAT_MSG_INSTANCE_CHAT', 'CHAT_MSG_INSTANCE_CHAT_LEADER',
	'CHAT_MSG_CHANNEL', 'CHAT_MSG_COMMUNITIES_CHANNEL', 'CHAT_MSG_BN_INLINE_TOAST_BROADCAST',
	'CHAT_MSG_SYSTEM', 'CHAT_MSG_AFK', 'CHAT_MSG_DND', 'CHAT_MSG_BN_INLINE_TOAST_ALERT', 'CHAT_MSG_GUILD_ACHIEVEMENT',
}

-- A message event filter (ChatFrameFilters.lua): the first return says whether
-- to drop the message, the rest replace the arguments.
local function Filter(frame, event, msg, ...)
	local config = CHT.config and CHT.config.copy
	if not config or not config.urls or issecretvalue(msg) or type(msg) ~= 'string' then return false end
	local new = CHT.Linkify(msg)
	if new ~= msg then return false, new, ... end
	return false
end

local function OnSetItemRef(_, link)
	local url = CHT.URLFromLink(link)
	if url then st:ShowCopyDialog('Copy link', url) end
end

function CHT:EnableURLs()
	if self.urlsEnabled then return end
	self.urlsEnabled = true
	local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
	for _, event in ipairs(EVENTS) do add(event, Filter) end
	EventRegistry:RegisterCallback('SetItemRef', OnSetItemRef, CHT)
end
