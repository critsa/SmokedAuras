--[[ Your buffs: read once when they change, then used by the ability groups (the buff an ability gives) and the buff groups
(an icon only while its buff is on you, whoever cast it). Short buffs you give yourself are learned as procs.

Also the spellbook (the editor's list, and which names are abilities: their buffs are not procs). --]]

local _, ns = ...
local Icon = ns.Icon

local Auras = { byID = {}, mine = {} } -- spell id -> buff; name -> buff of your own
ns.Auras = Auras

local records = {} -- (the tables are used again: nothing new is made on every change)

-- The spellbook -----------------------------------------------------------------------------------------------------

local spells, activeNames -- activeNames: the name of an ability -> its spell id

--- Your abilities: { { id, name, icon }, ... }: the spellbook's (not passive, not another specialisation's), then the
-- ones you added by id.
function ns.Spells()
	if spells then
		return spells
	end
	spells, activeNames = {}, {}
	local seen = {}
	local function Add(id)
		local name = GetSpellInfo(id)
		if name then
			local now = ns.Current(id) -- (a talent's spell in its place: shown, and its buff known, by that one)
			local nowName = GetSpellInfo(now) or name
			seen[id], seen[now] = true, true
			spells[#spells + 1] = { id = id, name = nowName, icon = GetSpellTexture(now) }
			activeNames[name] = id
			activeNames[nowName] = id
		end
	end
	for tab = 1, GetNumSpellTabs() or 0 do
		local _, _, offset, number, _, offSpec = GetSpellTabInfo(tab)
		if not offSpec or offSpec == 0 then
			for slot = (offset or 0) + 1, (offset or 0) + (number or 0) do
				local kind, id = GetSpellBookItemInfo(slot, 'spell')
				if kind == 'SPELL' and id and not seen[id] and not ns.Placeholder[id] and not IsPassiveSpell(slot, 'spell') then
					Add(id)
				end
			end
		end
	end
	local added = {}
	for id in pairs(ns.db.abilities or {}) do
		if not seen[id] then
			added[#added + 1] = id
		end
	end
	table.sort(added)
	for _, id in ipairs(added) do
		Add(id)
	end
	return spells
end

function ns.ForgetSpells()
	spells, activeNames = nil, nil
end

--- Adds an ability to the list by its spell id. Returns its name and whether it was added (false: it is there already);
-- nil for an id the game does not know.
function ns.AddAbility(id)
	ns.Load()
	id = tonumber(id)
	local name = id and GetSpellInfo(id)
	if not name then
		return nil
	end
	for _, spell in ipairs(ns.Spells()) do
		if spell.id == id or ns.Current(spell.id) == id then
			return name, false
		end
	end
	ns.db.abilities[id] = true
	ns.ForgetSpells()
	ns.Changed()
	return name, true
end

--- Takes an ability you added off the list (groups that have it keep it).
function ns.ForgetAbility(id)
	ns.db.abilities[id] = nil
	ns.ForgetSpells()
	ns.Changed()
end

-- Reading the buffs -------------------------------------------------------------------------------------------------

local itemNames = {} -- the spell name of an item in your groups -> true
local found -- (a buff of an ability was seen for the first time)

-- A buff of yours that has the name of one of your abilities (or of an item in a group) is the buff it gives: remembered,
-- so the editor can list it.
local function LearnBuff(id, name)
	ns.Spells()
	local key = activeNames[name] or (itemNames[name] and name)
	if key and ns.db.buffs[key] ~= id then
		ns.db.buffs[key] = id
		found = true
	end
end

local function ItemNames()
	for key in pairs(itemNames) do
		itemNames[key] = nil
	end
	for _, group in ipairs(ns.GroupList()) do
		for _, item in ipairs(group.items) do
			if item.kind == 'item' or item.kind == 'trinket' then
				local itemID = item.kind == 'trinket' and GetInventoryItemID('player', item.slot) or item.id
				local name = itemID and GetItemSpell(itemID)
				if name then
					itemNames[name] = true
				end
			end
		end
	end
end

local function Learn(id, name, duration, mine)
	local learned = ns.db.learned
	if learned[id] ~= nil or not mine or not duration or duration <= 0 or duration > ns.PROC_MAX then
		return
	end
	ns.Spells()
	if activeNames[name] then
		return -- (the buff of one of your abilities: not a proc)
	end
	local n = 0
	for _, on in pairs(learned) do
		if on then
			n = n + 1
		end
	end
	if n >= ns.LEARN_MAX then
		return
	end
	learned[id] = true
	if ns.OnLearned then
		ns.OnLearned()
	end
end

function Auras.Scan()
	local byID, mine = Auras.byID, Auras.mine
	for key in pairs(byID) do
		byID[key] = nil
	end
	for key in pairs(mine) do
		mine[key] = nil
	end
	ItemNames()
	for i = 1, 40 do
		local name, _, icon, count, _, duration, expires, caster, _, _, id = UnitAura('player', i, 'HELPFUL')
		if not name then
			break
		end
		local record = records[i]
		if not record then
			record = {}
			records[i] = record
		end
		local own = caster == 'player' or caster == 'pet' or caster == 'vehicle'
		record.name, record.icon, record.count, record.duration, record.expires = name, icon, count or 0, duration, expires
		record.mine, record.id = own, id
		if id then
			if not byID[id] or own then
				byID[id] = record
			end
			Learn(id, name, duration, own)
		end
		if own then
			mine[name] = record
			if id then
				LearnBuff(id, name)
			end
		end
	end
	if found then
		found = nil
		if ns.OnBuffFound then
			ns.OnBuffFound()
		end
	end
end

-- Your debuffs on the target (only for the icons that ask: "Track debuff on target") ---------------------------------

Auras.targetByID, Auras.targetByName = {}, {}
local targetRecords = {}

function Auras.ScanTarget()
	local byID, byName = Auras.targetByID, Auras.targetByName
	for key in pairs(byID) do
		byID[key] = nil
	end
	for key in pairs(byName) do
		byName[key] = nil
	end
	for i = 1, 40 do
		-- (the game gives only your own with the PLAYER filter)
		local name, _, _, count, _, _, expires, _, _, _, id = UnitAura('target', i, 'HARMFUL|PLAYER')
		if not name then
			break
		end
		local record = targetRecords[i]
		if not record then
			record = {}
			targetRecords[i] = record
		end
		record.count, record.expires = count or 0, expires
		byName[name] = record
		if id then
			byID[id] = record
		end
	end
end

-- The buff groups ---------------------------------------------------------------------------------------------------

function Auras.UpdateAll()
	for _, frame in ipairs(ns.Groups.frames) do
		if frame.group and frame.group.kind == 'buff' then
			local changed = false
			for _, icon in ipairs(frame.icons) do
				local item = icon.item
				if item then
					local buff = Auras.byID[item.id]
					changed = ns.Groups.SetVisible(icon, buff or ns.editing) or changed
					if buff then
						Icon.SetTexture(icon, buff.icon)
						Icon.SetTint(icon, 1, 1, 1)
						Icon.SetCount(icon, buff.count > 1 and buff.count or '')
						-- (the same buff, the same end: the time just runs on)
						if icon.expires ~= (buff.expires and buff.expires > 0 and buff.expires or nil) then
							Icon.SetTime(icon, buff.expires)
						end
						Icon.Glow(icon, 'buff', ns.Option(item, 'buffGlow'))
					else
						if icon.expires then
							Icon.SetTime(icon, nil)
						end
						Icon.Glow(icon, 'buff', false)
						if ns.editing then
							Icon.SetTexture(icon, GetSpellTexture(item.id))
							Icon.SetTint(icon, 0.6, 0.6, 0.6, true)
							Icon.SetCount(icon, '')
						end
					end
				end
			end
			if changed then
				ns.Groups.Arrange(frame)
			end
		end
	end
end

--- The proc list of the editor: the starter list of your specialisation, then what was learned on this character and what
-- you added by id (on any character).
function ns.Procs()
	local list, seen = {}, {}
	local function Add(id, learned)
		local name = GetSpellInfo(id)
		if name and not seen[id] then
			seen[id] = true
			list[#list + 1] = { id = id, name = name, icon = GetSpellTexture(id), learned = learned }
		end
	end
	for _, id in ipairs(ns.ProcList[ns.SpecID()] or {}) do
		if ns.db.learned[id] ~= false then
			Add(id)
		end
	end
	local ids, listed = {}, {}
	for id, on in pairs(ns.db.learned) do
		if on then
			ids[#ids + 1], listed[id] = id, true
		end
	end
	for id in pairs(ns.account.ids) do
		if not listed[id] and ns.db.learned[id] ~= false then
			ids[#ids + 1] = id
		end
	end
	table.sort(ids)
	for _, id in ipairs(ids) do
		Add(id, true)
	end
	return list
end

--- Takes a proc off the list (it is not learned again; adding its id brings it back).
function ns.ForgetProc(id)
	ns.db.learned[id] = false
	ns.account.ids[id] = nil -- (an id added by hand leaves the list of every character; groups that have it keep it)
	if ns.OnChanged then
		ns.OnChanged()
	end
end
