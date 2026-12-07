--[[ Settings (per character and specialisation), the groups and their icons, the events and the one update.

The game's events only MARK what changed; one update runs on the next frame, however many events came. Only the events the
current groups need are listened to: with no group, nothing runs.

An icon of a group is a small table:
  { kind = 'spell', id = spellID }      an ability
  { kind = 'item', id = itemID }        a usable item of the bags
  { kind = 'trinket', slot = 13 or 14 } whatever is worn there
  { kind = 'buff', id = spellID }       a buff, in a buff group (any caster)
  { kind = 'alert', id = spellID, ... } a buff or debuff of an alert group (Alerts.lua)

A specialisation's list holds groups of its own, and links ({ ref = id }) to SHARED groups, which are kept once for the
whole account (SmokedAurasDB.shared): what is changed in a shared group changes for everyone who linked it. --]]

local addonName, ns = ...

function ns.Print(text)
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage('|cff33ff99SmokedAuras|r: ' .. text)
	end
end

-- Settings ----------------------------------------------------------------------------------------------------------

-- The "Ready check" sound (8960) is no longer offered: entries that had it get "Raid warning" (8959).
local function OldSounds(group)
	if group.kind == 'alert' then
		for _, item in ipairs(group.items) do
			if item.sound == 8960 then
				item.sound = 8959
			end
		end
	end
end

local function Load()
	if ns.db then
		return
	end
	SmokedAurasCharDB = SmokedAurasCharDB or {}
	ns.db = SmokedAurasCharDB
	ns.db.specs = ns.db.specs or {}
	ns.db.learned = ns.db.learned or {} -- spell id -> true: the procs seen on you; false: taken off the list
	ns.db.abilities = ns.db.abilities or {} -- spell id -> true: the abilities you added by id (this character's)
	ns.db.buffs = ns.db.buffs or {} -- ability (spell id, or an item's spell name) -> the id of the buff it was seen to give you
	SmokedAurasDB = SmokedAurasDB or {} -- (the account's: the shared groups)
	ns.account = SmokedAurasDB
	ns.account.shared = ns.account.shared or {}
	ns.account.ids = ns.account.ids or {} -- spell id -> true: the ids you added by hand, for all your characters
	for _, group in pairs(ns.account.shared) do
		OldSounds(group)
	end
	for _, spec in pairs(ns.db.specs) do
		for _, entry in ipairs(spec.groups or {}) do
			if not entry.ref then
				OldSounds(entry)
			end
		end
	end
	-- (once: the ids that were already in this character's buff groups join them)
	if not ns.db.idsShared then
		ns.db.idsShared = true
		for _, spec in pairs(ns.db.specs) do
			for _, group in ipairs(spec.groups or {}) do
				if group.kind == 'buff' then
					for _, item in ipairs(group.items) do
						ns.account.ids[item.id] = true
					end
				end
			end
		end
	end
end
ns.Load = Load

--- The id of the current specialisation (0: none yet).
function ns.SpecID()
	local index = GetSpecialization and GetSpecialization()
	local id = index and GetSpecializationInfo(index)
	return id or 0
end

--- What the current specialisation saved: its own groups and links to shared ones.
function ns.Entries()
	Load()
	local id = ns.SpecID()
	local spec = ns.db.specs[id]
	if not spec then
		spec = { groups = {} }
		ns.db.specs[id] = spec
	end
	return spec.groups
end

local resolved = {} -- (filled again each time: nothing new is made)

--- The groups of the current specialisation, the linked ones included.
function ns.GroupList()
	local entries = ns.Entries()
	for i = #resolved, 1, -1 do
		resolved[i] = nil
	end
	for _, entry in ipairs(entries) do
		local group = entry
		if entry.ref then
			group = ns.account.shared[entry.ref]
		end
		resolved[#resolved + 1] = group
	end
	return resolved
end

-- Where a group is in the current specialisation's saved list.
local function EntryOf(group)
	for i, entry in ipairs(ns.Entries()) do
		if entry == group or (group.shareID and entry.ref == group.shareID) then
			return i
		end
	end
end

-- The groups --------------------------------------------------------------------------------------------------------

local function Changed()
	ns.Refresh()
	if ns.OnChanged then
		ns.OnChanged() -- (the editor, when it is open)
	end
end
ns.Changed = Changed

local PREFIX = { ability = 'Abilities ', buff = 'Buffs ', alert = 'Alerts ' }

--- A new group: kind 'ability', 'buff' or 'alert'.
function ns.NewGroup(kind)
	local groups = ns.GroupList()
	local group = { kind = PREFIX[kind] and kind or 'ability', items = {} }
	for key, value in pairs(ns.GroupDefaults) do
		group[key] = value
	end
	if group.kind == 'alert' then
		for key, value in pairs(ns.AlertDefaults) do
			group[key] = value
		end
	end
	local n = 1
	for _, other in ipairs(groups) do
		if other.kind == group.kind then
			n = n + 1
		end
	end
	group.name = PREFIX[group.kind] .. n
	local entries = ns.Entries()
	entries[#entries + 1] = group
	Changed()
	return group
end

--- Takes a group away from this specialisation (a shared one stays shared: only the link goes).
function ns.DeleteGroup(group)
	local at = EntryOf(group)
	if at then
		table.remove(ns.Entries(), at)
		Changed()
	end
end

--- What a dragged icon becomes in a group, or nil when the group does not take it. A spell dropped into a buff group is
-- followed as a buff of that id.
function ns.EntryFor(group, entry)
	if group.kind == 'alert' then
		return entry.kind == 'alert' and entry or nil -- (added by spell id in the editor)
	end
	if group.kind == 'buff' then
		if (entry.kind == 'buff' or entry.kind == 'spell') and entry.id then
			if entry.kind == 'buff' then
				return entry
			end
			return { kind = 'buff', id = ns.BuffID(entry) or entry.id } -- (an ability: the buff it gives)
		end
		return nil
	end
	if entry.kind == 'spell' or entry.kind == 'item' or entry.kind == 'trinket' then
		return entry
	end
	return nil
end

local function Same(a, b)
	return a.kind == b.kind and a.id == b.id and a.slot == b.slot and a.unit == b.unit and a.helpful == b.helpful
end

--- Where the icon is in the group (nil: not in it).
function ns.IndexOf(group, entry)
	for i, item in ipairs(group.items) do
		if item == entry or Same(item, entry) then
			return i
		end
	end
end

--- Puts an icon into a group at `index` (nil: at the end). One of a kind per group: one already there moves.
-- `from`: the group it is dragged out of (it leaves it, and keeps its options).
function ns.Place(group, entry, index, from)
	local new = ns.EntryFor(group, entry)
	if not new then
		return false
	end
	if from and from ~= group then
		local at = ns.IndexOf(from, entry)
		if at then
			table.remove(from.items, at)
		end
	end
	local at = ns.IndexOf(group, new)
	if at then
		new = table.remove(group.items, at)
		if index and at < index then
			index = index - 1
		end
	elseif new == entry and not from then
		-- (a copy: the palette keeps its own table)
		local copy = {}
		for key, value in pairs(entry) do
			copy[key] = value
		end
		new = copy
	end
	index = math.max(1, math.min(index or (#group.items + 1), #group.items + 1))
	table.insert(group.items, index, new)
	Changed()
	return true
end

function ns.Remove(group, item)
	local at = ns.IndexOf(group, item)
	if at then
		table.remove(group.items, at)
		Changed()
	end
end

--- Adds a buff by its spell id (to a group, and to the proc list of ALL your characters). Returns its name, or nil for an
-- id the game does not know.
function ns.AddBuffID(id, group)
	Load()
	id = tonumber(id)
	local name = id and GetSpellInfo(id)
	if not name then
		return nil
	end
	ns.account.ids[id] = true
	ns.db.learned[id] = nil -- (it may have been taken off this character's list before)
	if group then
		ns.Place(group, { kind = 'buff', id = id })
	else
		Changed()
	end
	return name
end

local function Copy(value)
	if type(value) ~= 'table' then
		return value
	end
	local copy = {}
	for k, v in pairs(value) do
		copy[k] = Copy(v)
	end
	return copy
end

-- A group of one's own from a shared one.
local function Own(group)
	local copy = Copy(group)
	copy.shareID, copy.scope, copy.class, copy.spec = nil, nil, nil, nil
	return copy
end

--- The groups of another specialisation, copied into this one (added to what is there; links stay links). With only
-- (its place in that specialisation's list): that group alone.
function ns.CopySpec(id, only)
	Load()
	local from = ns.db.specs[id]
	if not from or id == ns.SpecID() then
		return
	end
	local entries = ns.Entries()
	local linked = {}
	for _, entry in ipairs(entries) do
		if entry.ref then
			linked[entry.ref] = true
		end
	end
	for i, entry in ipairs(from.groups) do
		if (not only or i == only) and not (entry.ref and linked[entry.ref]) then
			entries[#entries + 1] = Copy(entry)
		end
	end
	Changed()
end

-- Shared groups -----------------------------------------------------------------------------------------------------

local function Class()
	return select(2, UnitClass('player'))
end

--- Shares a group with 'spec' (characters of this specialisation), 'class' or 'account', or stops sharing it (nil): this
-- specialisation then gets its own copy; whoever else linked it keeps it. Returns the group now in its place.
function ns.SetShare(group, scope)
	local at = EntryOf(group)
	if not at then
		return
	end
	if scope then
		if not group.shareID then
			ns.account.nextID = (ns.account.nextID or 0) + 1
			group.shareID = ns.account.nextID
			ns.account.shared[group.shareID] = group
			ns.Entries()[at] = { ref = group.shareID }
		end
		group.scope, group.class, group.spec = scope, Class(), ns.SpecID()
	elseif group.shareID then
		local own = Own(group)
		group.scope = nil -- (no longer offered)
		ns.Entries()[at] = own
		group = own
	end
	Changed()
	return group
end

--- Is the shared group already linked in this specialisation?
function ns.Linked(id)
	for _, entry in ipairs(ns.Entries()) do
		if entry.ref == id then
			return true
		end
	end
	return false
end

--- The shared groups offered to this character and specialisation, oldest first.
function ns.SharedList()
	Load()
	local list = {}
	local class, spec = Class(), ns.SpecID()
	for _, group in pairs(ns.account.shared) do
		if group.scope == 'account' or (group.scope == 'class' and group.class == class)
			or (group.scope == 'spec' and group.spec == spec) then
			list[#list + 1] = group
		end
	end
	table.sort(list, function(a, b)
		return a.shareID < b.shareID
	end)
	return list
end

--- Deletes a shared group for good, for every character: those who added it as universal lose it (their link finds
-- nothing); copies stay.
function ns.DeleteShared(id)
	Load()
	if not ns.account.shared[id] then
		return false
	end
	ns.account.shared[id] = nil
	for _, spec in pairs(ns.db.specs) do
		for i = #spec.groups, 1, -1 do
			if spec.groups[i].ref == id then
				table.remove(spec.groups, i)
			end
		end
	end
	Changed()
	return true
end

--- Adds a shared group: `universal` = the group itself (changes are for all), else a copy of one's own.
function ns.AddShared(id, universal)
	Load()
	local group = ns.account.shared[id]
	if not group then
		return false
	end
	local entries = ns.Entries()
	if universal then
		if ns.Linked(id) then
			return false
		end
		entries[#entries + 1] = { ref = id }
	else
		entries[#entries + 1] = Own(group)
	end
	Changed()
	return true
end

-- Events and the update ---------------------------------------------------------------------------------------------

local dirty = {}
local updater = CreateFrame('Frame')
updater:Hide()
ns.updater = updater -- (for the simulator)

--- Something changed: 'layout' (which icons there are), 'auras' (your buffs), 'target' (your debuffs on the target),
-- 'state' (cooldowns and the like).
function ns.Mark(what)
	dirty[what] = true
	updater:Show()
end

function ns.Update()
	local layout, auras, target = dirty.layout, dirty.auras, dirty.target
	dirty.layout, dirty.auras, dirty.target, dirty.state = nil, nil, nil, nil
	if layout then
		ns.Groups.Build()
	end
	if layout or auras then
		ns.Auras.Scan()
	end
	if layout or target then
		ns.Auras.ScanTarget()
	end
	ns.Abilities.UpdateAll()
	ns.Auras.UpdateAll()
end

updater:SetScript('OnUpdate', function(self)
	self:Hide()
	ns.Update()
end)

-- What each event marks, and which groups need it: 'ability' (an ability group exists), 'any' (any group), 'always'.
local EVENTS = {
	SPELL_UPDATE_COOLDOWN = { 'ability', 'state' },
	SPELL_UPDATE_CHARGES = { 'ability', 'state' },
	SPELL_UPDATE_USABLE = { 'ability', 'state' },
	BAG_UPDATE_COOLDOWN = { 'ability', 'state' },
	BAG_UPDATE_DELAYED = { 'ability', 'state' },
	SPELL_ACTIVATION_OVERLAY_GLOW_SHOW = { 'ability', 'state' },
	SPELL_ACTIVATION_OVERLAY_GLOW_HIDE = { 'ability', 'state' },
	PLAYER_EQUIPMENT_CHANGED = { 'ability', 'layout' },
	UNIT_AURA = { 'any', 'auras', unit = 'player' },
	SPELLS_CHANGED = { 'any', 'layout' },
	PLAYER_TALENT_UPDATE = { 'any', 'layout' },
	PLAYER_ENTERING_WORLD = { 'always', 'layout' },
	PLAYER_SPECIALIZATION_CHANGED = { 'always', 'layout', unit = 'player' },
}

local events = CreateFrame('Frame')
ns.events, ns.listening = events, {}

-- The target's debuffs have their own frame: nothing is heard unless an icon asks for them.
local targets = CreateFrame('Frame')
ns.targetEvents = targets -- (for the simulator)
targets:SetScript('OnEvent', function()
	ns.Mark('target')
end)

--- Listens to what the groups need now.
function ns.Listen()
	local any, ability, debuffs = false, false, false
	for _, group in ipairs(ns.GroupList()) do
		any = any or group.kind ~= 'alert' -- (an alert group has its own events: Alerts.lua)
		ability = ability or group.kind == 'ability'
		if group.kind == 'ability' then
			for _, item in ipairs(group.items) do
				debuffs = debuffs or ns.Option(item, 'trackDebuff')
			end
		end
	end
	if debuffs ~= (ns.listeningTarget or false) then
		ns.listeningTarget = debuffs or nil
		if debuffs then
			targets:RegisterUnitEvent('UNIT_AURA', 'target')
			targets:RegisterEvent('PLAYER_TARGET_CHANGED')
		else
			targets:UnregisterAllEvents()
		end
	end
	any = any or ns.editing
	for event, info in pairs(EVENTS) do
		local want = info[1] == 'always' or (info[1] == 'any' and any) or (info[1] == 'ability' and ability) and true or false
		if want ~= (ns.listening[event] or false) then
			ns.listening[event] = want or nil
			if not want then
				events:UnregisterEvent(event)
			elseif info.unit then
				events:RegisterUnitEvent(event, info.unit)
			else
				events:RegisterEvent(event)
			end
		end
	end
end

--- The groups (or the specialisation) changed: listen to what they need and build them again.
function ns.Refresh()
	ns.Listen()
	ns.Mark('layout')
end

function ns.SetEditing(on)
	ns.editing = on and true or false
	ns.Refresh()
end

events:RegisterEvent('ADDON_LOADED')
events:RegisterEvent('PLAYER_LOGIN')
events:SetScript('OnEvent', function(_, event, arg1)
	if event == 'ADDON_LOADED' then
		if arg1 == addonName then
			events:UnregisterEvent('ADDON_LOADED')
			Load()
		end
		return
	elseif event == 'PLAYER_LOGIN' then
		ns.Refresh()
		return
	end
	local info = EVENTS[event]
	if not info then
		return
	end
	if event == 'SPELLS_CHANGED' or event == 'PLAYER_TALENT_UPDATE' or event == 'PLAYER_SPECIALIZATION_CHANGED' then
		ns.ForgetSpells()
	end
	if event == 'PLAYER_SPECIALIZATION_CHANGED' then
		ns.Listen() -- (other groups: other needs)
		if ns.OnChanged then
			ns.OnChanged()
		end
	end
	ns.Mark(info[2])
end)

-- The editor --------------------------------------------------------------------------------------------------------

SLASH_SMOKEDAURAS1, SLASH_SMOKEDAURAS2 = '/smokedauras', '/sa'
SlashCmdList.SMOKEDAURAS = function(message)
	if (message or ''):lower():match('^%s*button') then
		Load()
		ns.account.hideButton = not ns.account.hideButton or nil
		ns.ApplyButton()
		ns.Print(ns.account.hideButton and 'the minimap button is hidden.' or 'the minimap button is shown.')
		return
	end
	if not ns.Options then
		local loaded, reason = LoadAddOn('SmokedAuras_Options')
		if not loaded or not ns.Options then
			ns.Print('the editor (SmokedAuras_Options) did not load: ' .. tostring(reason))
			return
		end
	end
	ns.Options.Toggle()
end
