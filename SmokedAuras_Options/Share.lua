--[[ Export and import: groups as a text you can copy and paste.

The text is "!SA1!" .. base64(checksum .. data) .. "!". The data is the groups written out by Write() and read back by
Read(), a small reader of our own: a pasted text can only ever become tables, words, numbers and yes / no. It is never
run as code. What it holds is then checked field by field (Clean) before anything is saved. --]]

local ns = SmokedAuras
local O = ns.Options
local window = O.window

local Share = {}
O.Share = Share

local PREFIX = '!SA1!'
local MAX_TEXT = 1000000 -- characters: far above any real setup
local MAX_DEPTH = 8
local MAX_GROUPS, MAX_ITEMS = 100, 500

-- Writing and reading ---------------------------------------------------------------------------------------------------
-- T / F: yes / no.  N12.5; : a number.  S5:hello : words, with their length.  { key value key value } : a table.

local function Write(value, out)
	local kind = type(value)
	if kind == 'boolean' then
		out[#out + 1] = value and 'T' or 'F'
	elseif kind == 'number' then
		out[#out + 1] = 'N' .. string.format('%.14g', value) .. ';'
	elseif kind == 'string' then
		out[#out + 1] = 'S' .. #value .. ':' .. value
	elseif kind == 'table' then
		local keys = {}
		for key in pairs(value) do
			if type(key) == 'string' or type(key) == 'number' then
				keys[#keys + 1] = key
			end
		end
		table.sort(keys, function(a, b)
			if type(a) == type(b) then
				return a < b
			end
			return type(a) == 'number'
		end)
		out[#out + 1] = '{'
		for _, key in ipairs(keys) do
			local item = value[key]
			local t = type(item)
			if t == 'boolean' or t == 'number' or t == 'string' or t == 'table' then
				Write(key, out)
				Write(item, out)
			end
		end
		out[#out + 1] = '}'
	end
end

-- Returns the value at `at` and where the next one starts; nil for anything that is not well formed.
local function Read(text, at, depth)
	local mark = text:sub(at, at)
	if mark == 'T' or mark == 'F' then
		return mark == 'T', at + 1
	elseif mark == 'N' then
		local stop = text:find(';', at + 1, true)
		local number = stop and tonumber(text:sub(at + 1, stop - 1))
		if not number or number ~= number or number > 1e15 or number < -1e15 then
			return nil
		end
		return number, stop + 1
	elseif mark == 'S' then
		local length = text:match('^(%d+):', at + 1)
		local from = length and at + #length + 2
		length = tonumber(length)
		if not length or from + length - 1 > #text then
			return nil
		end
		return text:sub(from, from + length - 1), from + length
	elseif mark == '{' and depth < MAX_DEPTH then
		local result = {}
		at = at + 1
		while text:sub(at, at) ~= '}' do
			local key, value
			key, at = Read(text, at, depth + 1)
			if type(key) ~= 'string' and type(key) ~= 'number' then
				return nil
			end
			value, at = Read(text, at, depth + 1)
			if value == nil then
				return nil
			end
			result[key] = value
		end
		return result, at + 1
	end
	return nil
end

local DIGITS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
local VALUE = {}
for i = 1, 64 do
	VALUE[DIGITS:sub(i, i)] = i - 1
end

local function ToBase64(data)
	local out = {}
	for i = 1, #data, 3 do
		local a, b, c = data:byte(i, i + 2)
		local n = a * 65536 + (b or 0) * 256 + (c or 0)
		for j = 1, 4 do
			if (j == 3 and not b) or (j == 4 and not c) then
				out[#out + 1] = '='
			else
				local digit = math.floor(n / 64 ^ (4 - j)) % 64 + 1
				out[#out + 1] = DIGITS:sub(digit, digit)
			end
		end
	end
	return table.concat(out)
end

local function FromBase64(text)
	if #text % 4 ~= 0 or not text:match('^[A-Za-z0-9+/]*=?=?$') then
		return nil
	end
	local out = {}
	for i = 1, #text, 4 do
		local n, bytes = 0, 3
		for j = 0, 3 do
			local value = VALUE[text:sub(i + j, i + j)]
			if not value then
				bytes = bytes - 1
			end
			n = n * 64 + (value or 0)
		end
		local a, b, c = math.floor(n / 65536), math.floor(n / 256) % 256, n % 256
		if bytes == 3 then
			out[#out + 1] = string.char(a, b, c)
		elseif bytes == 2 then
			out[#out + 1] = string.char(a, b)
		else
			out[#out + 1] = string.char(a)
		end
	end
	return table.concat(out)
end

-- (Adler-32: tells a damaged text from a whole one)
local function Checksum(data)
	local a, b = 1, 0
	for i = 1, #data do
		a = (a + data:byte(i)) % 65521
		b = (b + a) % 65521
	end
	return string.format('%04x%04x', b, a)
end

--- A table as a text to share (in lines of 100, so an edit box can wrap it).
function Share.Encode(data)
	local out = {}
	Write(data, out)
	local body = table.concat(out)
	local packed = ToBase64(Checksum(body) .. body)
	local lines = { PREFIX }
	for i = 1, #packed, 100 do
		lines[#lines + 1] = packed:sub(i, i + 99)
	end
	return table.concat(lines, '\n') .. '!'
end

--- The table in a shared text, or nil and what is wrong with it.
function Share.Decode(text)
	text = tostring(text or '')
	if #text > MAX_TEXT then
		return nil, 'This text is far too long.'
	end
	text = text:gsub('%s+', '')
	if text:sub(1, #PREFIX) ~= PREFIX then
		return nil, 'This is not a SmokedAuras text (it starts with ' .. PREFIX .. ').'
	end
	if #text <= #PREFIX or text:sub(-1) ~= '!' then
		return nil, 'The text is cut off: copy all of it, up to the last !'
	end
	local plain = FromBase64(text:sub(#PREFIX + 1, -2))
	local body = plain and plain:sub(9)
	if not body or plain:sub(1, 8) ~= Checksum(body) then
		return nil, 'The text is damaged: copy it again.'
	end
	local data, stop = Read(body, 1, 0)
	if type(data) ~= 'table' or stop ~= #body + 1 then
		return nil, 'The text is damaged: copy it again.'
	end
	return data
end

-- What a group is made of ---------------------------------------------------------------------------------------------

local function Id(value)
	if type(value) == 'number' and value >= 1 and value <= 10000000 and value % 1 == 0 then
		return value
	end
end

local function Number(value, low, high, other)
	if type(value) ~= 'number' then
		return other
	end
	return math.max(low, math.min(high, value))
end

local function Words(value, length)
	if type(value) == 'string' and value ~= '' then
		return value:sub(1, length)
	end
end

local function Flag(value)
	if type(value) == 'boolean' then
		return value
	end
end

local TAKES = {
	ability = { spell = true, item = true, trinket = true },
	buff = { buff = true },
	alert = { alert = true },
}

local function CleanItem(raw, groupKind)
	if type(raw) ~= 'table' or not TAKES[groupKind][raw.kind] then
		return nil
	end
	local item = { kind = raw.kind }
	if raw.kind == 'trinket' then
		if raw.slot ~= 13 and raw.slot ~= 14 then
			return nil
		end
		item.slot = raw.slot
	else
		item.id = Id(raw.id)
		if not item.id then
			return nil
		end
	end
	item.buffGlow = Flag(raw.buffGlow)
	if groupKind == 'ability' then
		item.greyCooldown, item.readyGlow, item.showBuff = Flag(raw.greyCooldown), Flag(raw.readyGlow), Flag(raw.showBuff)
		item.readyTime = Number(raw.readyTime, 0, 3600)
		item.buffID = Id(raw.buffID)
		item.trackDebuff = Flag(raw.trackDebuff)
	elseif groupKind == 'alert' then
		item.unit = (raw.unit == 'target' or raw.unit == 'boss1') and raw.unit or nil
		item.helpful, item.byName = Flag(raw.helpful), Flag(raw.byName)
		item.text, item.name = Words(raw.text, 200), Words(raw.name, 100)
		item.sound = Id(raw.sound)
		if item.sound == 8960 then item.sound = 8959 end -- (no longer offered)
		if type(raw.roles) == 'table' then
			item.roles = { TANK = Flag(raw.roles.TANK), HEALER = Flag(raw.roles.HEALER), DAMAGER = Flag(raw.roles.DAMAGER) }
		end
	end
	return item
end

local function CleanGroup(raw)
	if type(raw) ~= 'table' or not TAKES[raw.kind] or type(raw.items) ~= 'table' then
		return nil
	end
	local group = { kind = raw.kind, items = {} }
	for key, value in pairs(ns.GroupDefaults) do
		group[key] = value
	end
	if raw.kind == 'alert' then
		for key, value in pairs(ns.AlertDefaults) do
			group[key] = value
		end
		if type(raw.instanceOnly) == 'boolean' then
			group.instanceOnly = raw.instanceOnly
		end
		group.textSize = Number(raw.textSize, 10, 32, nil)
	end
	local name = Words(raw.name, 60)
	group.name = name and name:gsub('|', '') or 'Imported'
	group.orientation = raw.orientation == 'v' and 'v' or 'h'
	group.size = Number(raw.size, 20, 64, group.size)
	group.scale = Number(raw.scale, 0.5, 2, group.scale)
	group.gap = Number(raw.gap, 0, 20, group.gap)
	group.x = math.floor(Number(raw.x, -5000, 5000, 0))
	group.y = math.floor(Number(raw.y, -5000, 5000, 0))
	group.collapsed = raw.collapsed == true or nil
	for i = 1, math.min(#raw.items, MAX_ITEMS) do
		local item = CleanItem(raw.items[i], raw.kind)
		if item then
			group.items[#group.items + 1] = item
		end
	end
	return group
end

--- The text of these groups, with what their icons need to work elsewhere: the IDs you added by hand, and which buff
-- each ability was seen to give.
function Share.Export(groups)
	ns.Load()
	local data = { class = select(2, UnitClass('player')), spec = ns.SpecID(), groups = {}, ids = {}, abilities = {}, buffs = {} }
	for _, group in ipairs(groups) do
		local clean = CleanGroup(group) -- (a copy: sharing marks and anything unknown stay behind)
		if clean then
			data.groups[#data.groups + 1] = clean
			for _, item in ipairs(clean.items) do
				if item.kind == 'buff' and ns.account.ids[item.id] then
					data.ids[item.id] = true
				elseif item.kind == 'spell' then
					data.abilities[item.id] = ns.db.abilities[item.id]
					data.buffs[item.id] = ns.db.buffs[item.id]
				elseif item.kind == 'item' then
					local spell = GetItemSpell(item.id)
					if spell then
						data.buffs[spell] = ns.db.buffs[spell]
					end
				end
			end
		end
	end
	return Share.Encode(data)
end

--- What is in a pasted text, checked and ready to add; or nil and what is wrong.
function Share.Parse(text)
	local raw, problem = Share.Decode(text)
	if not raw then
		return nil, problem
	end
	local found = { class = Words(raw.class, 20), spec = Id(raw.spec), groups = {}, ids = {}, abilities = {}, buffs = {} }
	if type(raw.groups) == 'table' then
		for i = 1, math.min(#raw.groups, MAX_GROUPS) do
			found.groups[#found.groups + 1] = CleanGroup(raw.groups[i])
		end
	end
	if #found.groups == 0 then
		return nil, 'There are no groups in this text.'
	end
	for _, key in ipairs({ 'ids', 'abilities' }) do
		if type(raw[key]) == 'table' then
			for id, on in pairs(raw[key]) do
				if Id(id) and on == true then
					found[key][id] = true
				end
			end
		end
	end
	if type(raw.buffs) == 'table' then
		for key, id in pairs(raw.buffs) do
			if (Id(key) or Words(key, 100)) and Id(id) then
				found.buffs[key] = id
			end
		end
	end
	return found
end

--- Adds what Parse() found to the current specialisation. Nothing there is replaced.
function Share.Import(found)
	ns.Load()
	local entries = ns.Entries()
	for _, group in ipairs(found.groups) do
		entries[#entries + 1] = group
	end
	for id in pairs(found.ids) do
		ns.account.ids[id] = true
		ns.db.learned[id] = nil
	end
	for id in pairs(found.abilities) do
		ns.db.abilities[id] = true
	end
	for key, id in pairs(found.buffs) do
		ns.db.buffs[key] = ns.db.buffs[key] or id -- (what you have seen yourself stays)
	end
	ns.ForgetSpells()
	ns.Changed()
	return #found.groups
end

-- The window ------------------------------------------------------------------------------------------------------------

local function SpecName(found)
	local name, _
	if found.spec and GetSpecializationInfoByID then
		_, name = GetSpecializationInfoByID(found.spec)
	end
	local class = found.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[found.class] or found.class
	if class then
		return name and (name .. ' ' .. class) or class
	end
end

local function Describe(found)
	local lines = {}
	local from = SpecName(found)
	local other = found.class and found.class ~= select(2, UnitClass('player'))
	lines[1] = '|cff33ff99' .. #found.groups .. (#found.groups == 1 and ' group' or ' groups') .. '|r'
		.. (from and (' from a ' .. from) or '')
		.. (other and '  |cffff9933(another class: abilities you do not have stay hidden)|r' or '')
	for i, group in ipairs(found.groups) do
		if i > 4 and #found.groups > 5 then
			lines[#lines + 1] = '... and ' .. (#found.groups - i + 1) .. ' more'
			break
		end
		lines[#lines + 1] = group.name .. '  |cff999999' .. O.KINDS[group.kind] .. ', ' .. #group.items .. ' icons|r'
	end
	return table.concat(lines, '\n')
end

local box
local function Box()
	if box then
		return box
	end
	box = O.Box(CreateFrame('Frame', nil, window), 1)
	box:Hide()
	box:SetFrameStrata('DIALOG')
	box:SetFrameLevel(40)
	box:EnableMouse(true)
	box:SetSize(480, 330)
	box:SetPoint('CENTER', window, 'CENTER', 0, 0)
	box.title = O.Label(box, '', 'GameFontNormal')
	box.title:SetPoint('TOPLEFT', 12, -10)
	box.hint = O.Label(box, '', 'GameFontDisableSmall')
	box.hint:SetPoint('TOPLEFT', 12, -28)
	box.close = CreateFrame('Button', nil, box, 'UIPanelCloseButton')
	box.close:SetPoint('TOPRIGHT', 2, 2)

	local area = O.Box(CreateFrame('Frame', nil, box), 0.5)
	area:SetPoint('TOPLEFT', 12, -48)
	area:SetSize(456, 170)
	local scroll = CreateFrame('ScrollFrame', 'SmokedAurasShareScroll', area, 'UIPanelScrollFrameTemplate')
	scroll:SetPoint('TOPLEFT', 4, -4)
	scroll:SetSize(424, 162)
	local edit = CreateFrame('EditBox', nil, scroll)
	edit:SetMultiLine(true)
	edit:SetMaxLetters(0)
	edit:SetAutoFocus(false)
	edit:SetFontObject(ChatFontSmall or GameFontHighlightSmall)
	edit:SetSize(424, 162)
	scroll:SetScrollChild(edit)
	-- (a click anywhere in the area goes into the box)
	area:EnableMouse(true)
	area:SetScript('OnMouseDown', function()
		edit:SetFocus()
	end)
	edit:SetScript('OnEscapePressed', function()
		box:Hide()
	end)
	box.edit = edit

	box.result = O.Label(box, '')
	box.result:SetPoint('TOPLEFT', 12, -226)
	box.result:SetWidth(456)
	box.result:SetJustifyV('TOP')
	box.add = O.Button(box, 'Add these groups', 140, function()
		if box.found then
			local n = Share.Import(box.found)
			box.found = nil
			box:Hide()
			ns.Print('added ' .. n .. (n == 1 and ' group.' or ' groups.'))
		end
	end)
	box.add:SetPoint('BOTTOMRIGHT', -12, 10)

	-- (a long paste changes the text many times: it is read once, on the next frame)
	local function Check()
		box:SetScript('OnUpdate', nil)
		local text = edit:GetText()
		local found, problem
		if text:match('%S') then
			found, problem = Share.Parse(text)
		end
		box.found = found
		box.result:SetText(found and Describe(found) or (problem and ('|cffff4040' .. problem .. '|r')) or '')
		box.add:SetEnabled(found ~= nil)
	end
	edit:SetScript('OnTextChanged', function(self)
		if box.text then
			-- (an export: the text stays as it is, selected)
			if self:GetText() ~= box.text then
				self:SetText(box.text)
				self:HighlightText()
			end
		else
			box:SetScript('OnUpdate', Check)
		end
	end)
	box:SetScript('OnHide', function()
		box:SetScript('OnUpdate', nil)
		box.found, box.text = nil, nil
		edit:SetText('')
		edit:ClearFocus()
	end)
	O.shareBox = box
	return box
end

local function Open(title, hint, text)
	O.ClosePopups()
	local share = Box()
	share.text = text
	share.found = nil
	share.title:SetText(title)
	share.hint:SetText(hint)
	share.result:SetText('')
	share.add:SetShown(not text)
	share.add:SetEnabled(false)
	share:Show()
	share.edit:SetText(text or '')
	share.edit:SetFocus()
	if text then
		share.edit:HighlightText()
		share.result:SetText(#text .. ' characters.')
	end
end

--- Shows the text of these groups, ready to copy.
function O.OpenExport(groups)
	if #groups == 0 then
		ns.Print('there are no groups to export.')
		return
	end
	local what = #groups == 1 and groups[1].name or (#groups .. ' groups')
	Open('Export: ' .. what, 'Press Ctrl+C to copy, then paste it wherever you like.', Share.Export(groups))
end

function O.OpenImport()
	Open('Import string', 'Click in the box and press Ctrl+V. The groups are added to this specialisation.')
end

-- The buttons at the top of the window.
local import = O.Button(window, 'Import string', 108, O.OpenImport)
import:SetPoint('TOPRIGHT', -32, -10)
local exportAll = O.Button(window, 'Export all', 90, function()
	O.OpenExport(ns.GroupList())
end)
exportAll:SetPoint('RIGHT', import, 'LEFT', -4, 0)
O.importButton, O.exportAllButton = import, exportAll
