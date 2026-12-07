--[[ Alert groups: a big icon, with your own words under it, only while a listed buff or debuff is on you, your target or
the first boss. A sound can play when it appears.

A group of this kind may list hundreds of auras, so it works the other way round from the other groups: no icon per entry,
only a lookup table, and icons only for what is active. It has its own events (UNIT_AURA of the units its entries name)
and its own update (at most one per frame), and listens to nothing outside dungeons and raids unless told otherwise.
No combat log.

An entry: { kind = 'alert', id = spellID, unit = 'player' | 'target' | 'boss1' (nil: you), helpful = true (nil: a debuff),
byName = true (any aura with this name), name = 'its name' (when the id's name is not it), text = 'words under the icon',
sound = a sound kit id, roles = { TANK = true, ... } (nil: every role) } --]]

local _, ns = ...
local Icon = ns.Icon

local Alerts = {}
ns.Alerts = Alerts

local SOUND_GAP = 2   -- seconds before the same entry may sound again
local SAMPLES = 3     -- icons shown in the editor, so the group can be placed
ns.preview = {}       -- group -> the entries on its open page in the editor: those are shown instead (never saved)

local UNITS = { 'player', 'target', 'boss1' }
local FILTERS = { 'HARMFUL', 'HELPFUL' }
local KEYS = {}
for _, unit in ipairs(UNITS) do
	KEYS[unit] = { HARMFUL = unit .. 'HARMFUL', HELPFUL = unit .. 'HELPFUL' }
end

local lookup = {}  -- unit .. filter -> { byID = {}, byName = {} } of lists of entries
local active = {}  -- unit .. filter -> { entry -> true }
local state = setmetatable({}, { __mode = 'k' }) -- entry -> what is on it now (it survives a rebuild)
local owner, order = {}, {}     -- entry -> its group frame, its place in the list
local frames = {}               -- the frames of the alert groups that are live
local changed = {}              -- frame -> true: draw it again
local dirty = {}                -- unit -> true: read it again

local reader = CreateFrame('Frame') -- UNIT_AURA of you and the target
local boss = CreateFrame('Frame')   -- UNIT_AURA of the first boss
local updater = CreateFrame('Frame')
updater:Hide()
Alerts.reader, Alerts.boss, Alerts.updater = reader, boss, updater -- (for the simulator)

--- Does the group work here (dungeons, raids and scenarios, unless it is set to work everywhere)?
local function Here(group)
	if group.instanceOnly == false then
		return true
	end
	local inside, kind = IsInInstance()
	return inside and (kind == 'party' or kind == 'raid' or kind == 'scenario') and true or false
end

local function Role()
	local index = GetSpecialization and GetSpecialization()
	return index and GetSpecializationRole and GetSpecializationRole(index) or nil
end

local function Wipe(t)
	for key in pairs(t) do
		t[key] = nil
	end
end

local function Add(map, key, item)
	local list = map[key]
	if not list then
		list = {}
		map[key] = list
	end
	list[#list + 1] = item
end

-- Drawing -----------------------------------------------------------------------------------------------------------

local function AlertIcon(frame, index)
	local icon = frame.alertIcons[index]
	if not icon then
		icon = Icon.New(frame)
		icon.label = icon.over:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
		icon.label:SetPoint('TOP', icon, 'BOTTOM', 0, -3)
		frame.alertIcons[index] = icon
	end
	return icon
end

local TEXT_SIZE = 16 -- of the words (group.textSize; nil: this, the size of the game's large font)
local TEXT_MAX = 220 -- at that size: wider words wrap

local function Put(frame, n, item, s, at)
	local group = frame.group
	local size = group.size
	local icon = AlertIcon(frame, n)
	icon.item, icon.group = item, group
	Icon.SetSize(icon, size)
	local text = group.textSize or TEXT_SIZE
	if icon.textSize ~= text then
		icon.textSize = text
		local font, _, flags = GameFontNormalLarge:GetFont()
		icon.label:SetFont(font, text, flags)
	end
	local widest = TEXT_MAX * text / TEXT_SIZE
	-- The words are as wide as they need, past the icon too; only very long ones go to a second line.
	icon.label:SetWidth(0)
	icon.label:SetText(item.text or '')
	local wide = icon.label:GetStringWidth() or 0
	if wide > widest then
		wide = widest
		icon.label:SetWidth(widest)
	end
	Icon.SetTexture(icon, s and s.icon or GetSpellTexture(item.id))
	Icon.SetCount(icon, s and s.count > 1 and s.count or '')
	local expires = s and s.expires and s.expires > 0 and s.expires or nil
	if icon.expires ~= expires then
		Icon.SetTime(icon, expires)
	end
	icon:ClearAllPoints()
	local taken
	if group.orientation == 'v' then
		-- (one under the other: room for the words between them)
		icon:SetPoint('TOPLEFT', frame, 'TOPLEFT', 0, -at)
		taken = size + math.max(text + 8, (icon.label:GetStringHeight() or 0) + 6)
	else
		-- (side by side: each takes the width of its words, with the icon in the middle, so words do not cross)
		taken = math.max(size, wide)
		icon:SetPoint('TOPLEFT', frame, 'TOPLEFT', at + (taken - size) / 2, 0)
	end
	icon:Show()
	return taken
end

local shown = {} -- (used again for every drawing)
local function ByPlace(a, b)
	return order[a] < order[b]
end

local function Draw(frame)
	local group = frame.group
	for i = #shown, 1, -1 do
		shown[i] = nil
	end
	if ns.editing then
		local page = ns.preview[group]
		for i = 1, page and #page or math.min(SAMPLES, #group.items) do
			shown[i] = (page or group.items)[i]
		end
	else
		for _, set in pairs(active) do
			for item in pairs(set) do
				if owner[item] == frame then
					shown[#shown + 1] = item
				end
			end
		end
		table.sort(shown, ByPlace)
	end
	local n = #shown
	local at, gap = 0, group.gap
	for i = 1, n do
		at = at + Put(frame, i, shown[i], not ns.editing and state[shown[i]] or nil, at) + gap
	end
	for i = n + 1, #frame.alertIcons do
		Icon.Release(frame.alertIcons[i])
	end
	local size = group.size
	local long = n > 0 and at - gap or size
	if group.orientation == 'v' then
		frame:SetSize(size, long)
	else
		frame:SetSize(long, size)
	end
end

-- Reading -----------------------------------------------------------------------------------------------------------

local stamp = 0
local sounded = {} -- sound -> true: played in this update already
local taken = {}   -- frame -> true: the aura being read has its icon there already (one icon per aura and group)

local function Match(list, key, icon, count, expires)
	for _, item in ipairs(list) do
		local s = state[item]
		if not s then
			s = {}
			state[item] = s
		end
		if s.seen ~= stamp and not taken[owner[item]] then
			taken[owner[item]] = true
			s.seen, s.icon, s.count, s.expires = stamp, icon, count or 0, expires
			changed[owner[item]] = true
			active[key][item] = true
			if not s.on then
				s.on = true
				local sound = item.sound
				local now = GetTime()
				if sound and not ns.editing and not sounded[sound] and now >= (s.soundAfter or 0) then
					sounded[sound] = true
					s.soundAfter = now + SOUND_GAP
					PlaySound(sound, 'Master')
				end
			end
		end
	end
end

local function Read(unit, filter)
	local key = KEYS[unit][filter]
	local map = lookup[key]
	if not map then
		return
	end
	stamp = stamp + 1
	for i = 1, 40 do
		local name, _, icon, count, _, _, expires, _, _, _, id = UnitAura(unit, i, filter)
		if not name then
			break
		end
		Wipe(taken)
		local list = id and map.byID[id] -- (the entry with this id wins over one with only its name)
		if list then
			Match(list, key, icon, count, expires)
		end
		list = map.byName[name]
		if list then
			Match(list, key, icon, count, expires)
		end
	end
	for item in pairs(active[key]) do
		local s = state[item]
		if s.seen ~= stamp then
			s.on = false
			active[key][item] = nil
			if owner[item] then
				changed[owner[item]] = true
			end
		end
	end
end

function Alerts.Update()
	Wipe(sounded)
	for _, unit in ipairs(UNITS) do
		if dirty[unit] then
			dirty[unit] = nil
			for _, filter in ipairs(FILTERS) do
				Read(unit, filter)
			end
		end
	end
	for frame in pairs(changed) do
		changed[frame] = nil
		if frame.group and frame.group.kind == 'alert' then
			Draw(frame)
		end
	end
end

updater:SetScript('OnUpdate', function(self)
	self:Hide()
	Alerts.Update()
end)

local function Mark(unit)
	dirty[unit] = true
	updater:Show()
end

local function OnEvent(_, event, unit)
	if event == 'UNIT_AURA' then
		Mark(unit)
	elseif event == 'PLAYER_TARGET_CHANGED' then
		Mark('target')
	else -- INSTANCE_ENCOUNTER_ENGAGE_UNIT
		Mark('boss1')
	end
end
reader:SetScript('OnEvent', OnEvent)
boss:SetScript('OnEvent', OnEvent)

-- Building ----------------------------------------------------------------------------------------------------------

local used = {} -- unit -> true: some entry watches it

local function Listen()
	reader:UnregisterAllEvents()
	boss:UnregisterAllEvents()
	if used.player and used.target then
		reader:RegisterUnitEvent('UNIT_AURA', 'player', 'target')
	elseif used.player or used.target then
		reader:RegisterUnitEvent('UNIT_AURA', used.player and 'player' or 'target')
	end
	if used.target then
		reader:RegisterEvent('PLAYER_TARGET_CHANGED')
	end
	if used.boss1 then
		boss:RegisterUnitEvent('UNIT_AURA', 'boss1')
		boss:RegisterEvent('INSTANCE_ENCOUNTER_ENGAGE_UNIT')
	end
end

--- After the group frames were made: the lookup tables and the events for what is listed now.
function Alerts.Build()
	for i = #frames, 1, -1 do
		frames[i] = nil
	end
	Wipe(lookup)
	Wipe(owner)
	Wipe(order)
	Wipe(used)
	local role = Role()
	for _, frame in ipairs(ns.Groups.frames) do
		local group = frame.group
		if group and group.kind == 'alert' then
			frame.alertIcons = frame.alertIcons or {}
			frames[#frames + 1] = frame
			if not ns.editing and Here(group) then
				for i, item in ipairs(group.items) do
					if not (item.roles and role and not item.roles[role]) then
						local unit = item.unit or 'player'
						local key = KEYS[unit] and KEYS[unit][item.helpful and 'HELPFUL' or 'HARMFUL']
						if key then
							local map = lookup[key]
							if not map then
								map = { byID = {}, byName = {} }
								lookup[key] = map
								active[key] = active[key] or {}
							end
							owner[item], order[item], used[unit] = frame, i, true
							Add(map.byID, item.id, item)
							if item.byName then
								local name = item.name or GetSpellInfo(item.id)
								if name then
									Add(map.byName, name, item)
								end
							end
						end
					end
				end
			end
		elseif frame.alertIcons then -- (the frame is another kind of group now, or none)
			for _, icon in ipairs(frame.alertIcons) do
				Icon.Release(icon)
			end
		end
	end
	-- (what is no longer watched is no longer active)
	for key, set in pairs(active) do
		for item in pairs(set) do
			if not (lookup[key] and owner[item]) then
				state[item].on = false
				set[item] = nil
			end
		end
	end
	Listen()
	for _, frame in ipairs(frames) do
		changed[frame] = true
	end
	for unit in pairs(used) do
		dirty[unit] = true
	end
	Alerts.Update()
end
