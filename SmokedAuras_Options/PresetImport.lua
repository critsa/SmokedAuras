--[[ "Import Apaki presets": a box with one checkbox for each list of the library (Presets.lua). What is imported becomes
new shared groups (a class list: each group for its specialisation; the dungeon alerts: the whole account), shown in "Shared Groups".
Nothing you have is changed: a name already taken gets "-1", "-2" and so on. --]]

local ns = SmokedAuras
local O = ns.Options
local window = O.window

local LISTS = {
	{ 'ALERTS', 'Dungeon alerts' },
	{ 'DEATHKNIGHT', 'Death Knight', 'Blood, Frost, Unholy' },
	{ 'DEMONHUNTER', 'Demon Hunter', 'Havoc, Vengeance' },
	{ 'DRUID', 'Druid', 'Balance, Feral, Guardian, Restoration' },
	{ 'HUNTER', 'Hunter', 'Beast Mastery, Marksmanship, Survival' },
	{ 'MAGE', 'Mage', 'Arcane, Fire, Frost' },
	{ 'MONK', 'Monk', 'Brewmaster, Mistweaver, Windwalker' },
	{ 'PALADIN', 'Paladin', 'Holy, Protection, Retribution' },
	{ 'PRIEST', 'Priest', 'Discipline, Holy, Shadow' },
	{ 'ROGUE', 'Rogue', 'Assassination, Outlaw, Subtlety' },
	{ 'SHAMAN', 'Shaman', 'Elemental, Enhancement, Restoration' },
	{ 'WARLOCK', 'Warlock', 'Affliction, Demonology, Destruction' },
	{ 'WARRIOR', 'Warrior', 'Arms, Fury, Protection' },
}

-- The names in use: every shared group, and your own groups of every specialisation.
local function Taken()
	local taken = {}
	for _, group in pairs(ns.account.shared) do
		taken[group.name] = true
	end
	for _, spec in pairs(ns.db.specs) do
		for _, entry in ipairs(spec.groups) do
			if entry.name then
				taken[entry.name] = true
			end
		end
	end
	return taken
end

--- Adds the groups of these lists ({ 'PALADIN', ... }). Returns how many, and how many of them under another name.
function O.ImportPresets(keys)
	ns.GroupList() -- (the saved settings are read)
	local taken = Taken()
	local added, renamed = 0, 0
	for _, key in ipairs(keys) do
		for _, group in ipairs(O.Presets[key]()) do
			local name, n = group.name, 0
			while taken[name] do
				n = n + 1
				name = group.name .. '-' .. n
			end
			if n > 0 then
				renamed = renamed + 1
			end
			taken[name] = true
			group.name = name
			group.collapsed = true
			if key == 'ALERTS' then
				group.scope, group.class, group.spec = 'account', select(2, UnitClass('player')), ns.SpecID()
			else
				group.scope = 'spec'
			end
			ns.account.nextID = (ns.account.nextID or 0) + 1
			group.shareID = ns.account.nextID
			ns.account.shared[group.shareID] = group
			added = added + 1
		end
	end
	ns.Changed()
	return added, renamed
end

local box
local function Chosen()
	local keys = {}
	for i, list in ipairs(LISTS) do
		if box.checks[i]:GetChecked() then
			keys[#keys + 1] = list[1]
		end
	end
	return keys
end

local function Counted()
	box.import:SetEnabled(#Chosen() > 0)
end

local function Box()
	if box then
		return box
	end
	box = CreateFrame('Button', nil, window) -- (the dark cover: it takes the clicks)
	box:Hide()
	box:SetFrameStrata('FULLSCREEN_DIALOG')
	box:SetAllPoints(UIParent)
	local shade = box:CreateTexture(nil, 'BACKGROUND')
	shade:SetAllPoints()
	shade:SetColorTexture(0, 0, 0, 0.5)
	local panel = O.Box(CreateFrame('Frame', nil, box), 1)
	panel:SetSize(460, 510)
	panel:SetPoint('CENTER', window, 'CENTER')
	panel:EnableMouse(true)
	local title = O.Label(panel, 'Import Apaki presets', 'GameFontNormal')
	title:SetPoint('TOPLEFT', 16, -12)
	local intro = O.Label(panel, 'Not in the mood for fiddling? Just want somewhere to start? Tick your class, press '
		.. 'Import, and go hit something. Tweak later (or never, we will not tell).', 'GameFontNormal')
	intro:SetPoint('TOPLEFT', 16, -34)
	intro:SetWidth(428)
	local text = O.Label(panel, 'Nothing is overwritten: the groups you have stay as they are. A preset whose name you '
		.. 'already have comes as a new group, e.g. "Holy Paladin Big-1".\n\nThe presets go to "Shared Groups": each class '
		.. 'group for its own specialisation, dungeon alerts for the whole account. Add them to a character from there.')
	text:SetPoint('TOPLEFT', 16, -78)
	text:SetWidth(428)
	box.checks = {}
	for i, list in ipairs(LISTS) do
		local words = list[3] and (list[2] .. '  |cff999999(' .. list[3] .. ')|r') or list[2]
		local check = O.Check(panel, words, Counted)
		check:SetPoint('TOPLEFT', 14, -150 - (i - 1) * 24)
		box.checks[i] = check
	end
	box.all = O.Button(panel, 'Select all', 100, function()
		local on = #Chosen() < #LISTS -- (all ticked already: none)
		for _, check in ipairs(box.checks) do
			check:SetChecked(on)
		end
		Counted()
	end)
	box.all:SetPoint('BOTTOMLEFT', 16, 14)
	box.cancel = O.Button(panel, 'Cancel', 100, function()
		box:Hide()
	end)
	box.cancel:SetPoint('BOTTOMRIGHT', -16, 14)
	box.import = O.Button(panel, 'Import', 100, function()
		local added, renamed = O.ImportPresets(Chosen())
		box:Hide()
		O.ShowTab('shared')
		ns.Print(added .. ' preset groups imported' .. (renamed > 0 and (' (' .. renamed .. ' under a new name)') or '')
			.. '. They are in "Shared Groups" of their specialisation.')
	end)
	box.import:SetPoint('RIGHT', box.cancel, 'LEFT', -6, 0)
	O.presetBox = box
	return box
end

function O.OpenPresets()
	O.ClosePopups()
	local frame = Box()
	for _, check in ipairs(frame.checks) do
		check:SetChecked(false)
	end
	Counted()
	frame:Show()
end

-- Light green, so a newcomer finds it (the red art of the game's buttons does not take a tint: its own flat look).
local button = CreateFrame('Button', nil, window)
button:SetSize(160, 20)
button:SetScript('OnClick', O.OpenPresets)
local edge = button:CreateTexture(nil, 'BACKGROUND')
edge:SetAllPoints()
edge:SetColorTexture(0.2, 0.45, 0.2, 1)
local face = button:CreateTexture(nil, 'BORDER')
face:SetPoint('TOPLEFT', 1, -1)
face:SetPoint('BOTTOMRIGHT', -1, 1)
face:SetColorTexture(0.56, 0.88, 0.52, 1)
local hover = button:CreateTexture(nil, 'HIGHLIGHT')
hover:SetAllPoints()
hover:SetColorTexture(1, 1, 1, 0.25)
local words = O.Label(button, 'Import Apaki presets', 'GameFontNormal')
words:SetPoint('CENTER')
words:SetTextColor(0.04, 0.16, 0.04)
words:SetShadowColor(0, 0, 0, 0)
button:SetPoint('RIGHT', O.exportAllButton, 'LEFT', -4, 0)
O.presetsButton = button
