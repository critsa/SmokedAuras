--[[ The ability groups: they show what the action buttons show.

Cooldown (the global one too), charges or count, the tint when it cannot be used, the game's proc glow; and the two extras:
a glow when it comes off cooldown, and the buff it puts on you, with its time, in its place while that is up.

"Ready" is found without watching: when something is on a real cooldown, one timer is set for the moment it ends. --]]

local _, ns = ...
local Icon = ns.Icon

local Abilities = {}
ns.Abilities = Abilities

-- Talents that put another spell in a spell's place: { the usual spell = { the talent's } }. Only asked when the game
-- does not say so itself (this client does not always have FindSpellOverrideByID).
local REPLACED = {
	[8122] = { 205369 },           -- Psychic Scream -> Mind Bomb
	[34433] = { 200174, 123040 },  -- Shadowfiend -> Mindbender
	[589] = { 204197 },            -- Shadow Word: Pain -> Purge the Wicked
	[31884] = { 231895, 216331 },  -- Avenging Wrath -> Crusade, Avenging Crusader
	[53563] = { 200025 },          -- Beacon of Light -> Beacon of Virtue
	[53595] = { 204019 },          -- Hammer of the Righteous -> Blessed Hammer
	[1022] = { 204018 },           -- Blessing of Protection -> Blessing of Spellwarding
	[184092] = { 213652 },         -- Light of the Protector -> Hand of the Protector
	[34428] = { 202168 },          -- Victory Rush -> Impending Victory
	[227847] = { 152277 },         -- Bladestorm -> Ravager
	[53] = { 200758 },             -- Backstab -> Gloomblade
	[186270] = { 259387 },         -- Raptor Strike -> Mongoose Bite
	[187708] = { 212436 },         -- Carve -> Butchery
	[198067] = { 192249 },         -- Fire Elemental -> Storm Elemental
	[1953] = { 212653 },           -- Blink -> Shimmer
	[109132] = { 115008 },         -- Roll -> Chi Torpedo
	[137639] = { 152173 },         -- Storm, Earth, and Fire -> Serenity
	[1850] = { 252216 },           -- Dash -> Tiger Dash
	[106951] = { 102543 },         -- Berserk -> Incarnation: King of the Jungle
	[43265] = { 152280 },          -- Death and Decay -> Defile
	[55090] = { 207311 },          -- Scourge Strike -> Clawing Shadows
}

-- The client's stand-ins for "the talent's ability of this row goes here" (a question mark, "Placeholder for level ..."):
-- Druid, Hunter, Monk, Shaman. With a talent of the row that is passive or does not replace them, the game answers with
-- the stand-in for the row's other talents. It is never a spell of yours.
local PLACEHOLDER = { [175682] = true, [175686] = true, [175697] = true, [216965] = true }
ns.Placeholder = PLACEHOLDER

--- What a spell is now (a talent may replace it with another one): asked of the game, then of the spellbook (its slot
-- holds the spell that is there now), then of the list above.
local function Current(id)
	local now = FindSpellOverrideByID and FindSpellOverrideByID(id)
	if now and now ~= id and not PLACEHOLDER[now] then
		return now
	end
	local slot = FindSpellBookSlotBySpellID and FindSpellBookSlotBySpellID(id)
	if slot then
		now = select(7, GetSpellInfo(slot, 'spell'))
		if now and now ~= id and not PLACEHOLDER[now] then
			return now
		end
	end
	local others = REPLACED[id]
	if others then
		for i = 1, #others do
			if IsPlayerSpell(others[i]) then
				return others[i]
			end
		end
	end
	return id
end
ns.Current = Current

--- The entries of a list that would only repeat another one: talents that replace each other are all, for the game,
-- the one you picked now. The entry of that spell itself is kept (else the first). Returns { [entry] = true }.
function Abilities.Doubles(items)
	local doubles, owner = {}, {}
	for _, item in ipairs(items) do
		if item.kind == 'spell' then
			local now = Current(item.id)
			local first = owner[now]
			if not first then
				owner[now] = item
			elseif item.id == now and first.id ~= now then
				doubles[first], owner[now] = true, item
			else
				doubles[item] = true
			end
		end
	end
	return doubles
end

--- Do you have it (is the icon shown)?
function Abilities.Has(item)
	if item.kind == 'spell' then
		return (IsPlayerSpell(item.id) or IsPlayerSpell(Current(item.id)) or IsSpellKnown(item.id, true)) and true or false
	elseif item.kind == 'trinket' then
		return GetInventoryItemID('player', item.slot) ~= nil
	end
	return true -- (an item you have none of stays, grey, as on the action bars)
end

-- One timer for the next cooldown that ends ------------------------------------------------------------------------

local scheduled
local function Schedule(at)
	if not C_Timer or (scheduled and scheduled <= at) then
		return
	end
	scheduled = at
	C_Timer.After(math.max(0.05, at - GetTime() + 0.05), function()
		scheduled = nil
		ns.Mark('state')
	end)
end

-- What is remembered of an icon from one update to the next, by its saved table (it survives a rebuild).
local state = setmetatable({}, { __mode = 'k' })

--- Follows "was on cooldown": when that ends, the ready glow (if asked for).
local function Ready(icon, item, onCooldown, ends)
	local s = state[item]
	if not s then
		s = {}
		state[item] = s
	end
	if onCooldown then
		Schedule(ends)
		s.ready, s.until_ = nil, nil
	elseif s.onCooldown and ns.Option(item, 'readyGlow') then
		local time = ns.Option(item, 'readyTime')
		s.ready = true
		s.until_ = time > 0 and (GetTime() + time) or nil
	end
	s.onCooldown = onCooldown
	if s.until_ and GetTime() >= s.until_ then
		s.ready, s.until_ = nil, nil
	elseif s.until_ then
		Schedule(s.until_)
	end
	Icon.Glow(icon, 'ready', s.ready and ns.Option(item, 'readyGlow'))
end

--- The id of the buff an ability or item gives you, if that is known: typed by you, seen on you before, or in the starter
-- list. nil: not known (it is still found by its name while it is up).
function ns.BuffID(item)
	if item.buffID then
		return item.buffID
	end
	local seen = ns.db and ns.db.buffs
	if item.kind == 'spell' then
		return seen and seen[item.id] or ns.AbilityBuffs[item.id]
	end
	local itemID = item.kind == 'trinket' and GetInventoryItemID('player', item.slot) or item.id
	local name = itemID and GetItemSpell(itemID)
	return name and seen and seen[name] or nil
end

-- The buff an ability or item gives you, if it is on you now.
local function BuffOf(item, name, id)
	if not ns.Option(item, 'showBuff') then
		return nil
	end
	local auras = ns.Auras
	if item.buffID then
		return auras.byID[item.buffID]
	end
	local known = ns.BuffID(item)
	local own = known and auras.byID[known]
	if own and own.mine then
		return own
	end
	own = id and auras.byID[id]
	if own and own.mine then
		return own
	end
	return name and auras.mine[name] or nil
end

-- Your debuff from this ability on the target, if the icon asks for it: by the id you typed, else by the name (the
-- debuff often has another id than the spell: Rake, Moonfire).
local function DebuffOf(item, name, id)
	if not ns.Option(item, 'trackDebuff') then
		return nil
	end
	local auras = ns.Auras
	if item.buffID then
		return auras.targetByID[item.buffID]
	end
	return (id and auras.targetByID[id]) or (name and auras.targetByName[name]) or nil
end

local function ShowBuff(icon, item, buff)
	Icon.SetTexture(icon, buff.icon)
	Icon.SetTint(icon, 1, 1, 1)
	Icon.SetCooldown(icon, 0, 0)
	Icon.SetCount(icon, buff.count > 1 and buff.count or '')
	Icon.SetTime(icon, buff.expires)
	Icon.Glow(icon, 'buff', ns.Option(item, 'buffGlow'))
end

local function NoBuff(icon)
	Icon.Glow(icon, 'buff', false)
end

local function Spell(icon, item)
	local id = Current(item.id)
	local name = GetSpellInfo(id)
	local start, duration, enable = GetSpellCooldown(id)
	local charges, most, chargeStart, chargeDuration = GetSpellCharges(id)
	local count = ''
	local onCooldown = enable ~= 0 and (duration or 0) > ns.GCD
	local ends = (start or 0) + (duration or 0)
	local shownStart, shownDuration = start, duration
	if charges and most and most > 1 then
		count = charges
		if charges > 0 then
			onCooldown = false
			if charges < most then
				shownStart, shownDuration = chargeStart, chargeDuration
			end
		end
	elseif GetSpellCount then
		local uses = GetSpellCount(id)
		count = uses and uses > 0 and uses or ''
	end
	Ready(icon, item, onCooldown, ends)
	Icon.Glow(icon, 'proc', IsSpellOverlayed and IsSpellOverlayed(id))
	local buff = BuffOf(item, name, id)
	if buff then
		return ShowBuff(icon, item, buff)
	end
	NoBuff(icon)
	Icon.SetTexture(icon, GetSpellTexture(id))
	local usable, noResource = IsUsableSpell(id)
	local grey = onCooldown and ns.Option(item, 'greyCooldown')
	if usable then
		Icon.SetTint(icon, 1, 1, 1, grey)
	elseif noResource then
		Icon.SetTint(icon, 0.5, 0.5, 1, grey)
	else
		Icon.SetTint(icon, 0.4, 0.4, 0.4, grey)
	end
	local debuff = DebuffOf(item, name, id)
	if debuff and debuff.expires and debuff.expires > GetTime() then
		Icon.SetTime(icon, debuff.expires, 'debuff')
		if count == '' and debuff.count > 1 then
			count = debuff.count
		end
	else
		Icon.SetTime(icon, onCooldown and ends or nil, true) -- (with charges: only when none is left)
	end
	Icon.SetCooldown(icon, shownStart, shownDuration, enable)
	Icon.SetCount(icon, count)
end

local function Item(icon, item)
	local itemID, start, duration, enable, count
	if item.kind == 'trinket' then
		itemID = GetInventoryItemID('player', item.slot)
		start, duration, enable = GetInventoryItemCooldown('player', item.slot)
	else
		itemID = item.id
		start, duration, enable = GetItemCooldown(itemID)
		count = GetItemCount(itemID, false, true)
	end
	if not itemID then
		return
	end
	local onCooldown = enable ~= 0 and (duration or 0) > ns.GCD
	Ready(icon, item, onCooldown, (start or 0) + (duration or 0))
	local name, second, third = GetItemSpell(itemID)
	local buff = BuffOf(item, name, type(third) == 'number' and third or (type(second) == 'number' and second) or nil)
	if buff then
		return ShowBuff(icon, item, buff)
	end
	NoBuff(icon)
	Icon.SetTexture(icon, GetItemIcon(itemID))
	if count == 0 then
		Icon.SetTint(icon, 0.5, 0.5, 0.5, true)
	else
		Icon.SetTint(icon, 1, 1, 1, onCooldown and ns.Option(item, 'greyCooldown'))
	end
	Icon.SetTime(icon, onCooldown and (start or 0) + (duration or 0) or nil, true)
	Icon.SetCooldown(icon, start, duration, enable)
	Icon.SetCount(icon, count and count ~= 1 and count or '')
end

local function Update(icon)
	if not icon.visible then
		return
	end
	local item = icon.item
	if item.kind == 'spell' then
		Spell(icon, item)
	else
		Item(icon, item)
	end
end

function Abilities.UpdateAll()
	ns.Groups.Each('ability', Update)
end
