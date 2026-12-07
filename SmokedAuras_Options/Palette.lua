--[[ The left side of the editor: what can be dragged into a group. Tabs: Abilities, Items, Procs; and Shared Groups, to add a group
shared by any of your characters: as universal (the group itself) or as a copy of your own. --]]

local ns = SmokedAuras
local O = ns.Options
local window = O.window

local SIZE, GAP, PER_ROW = 34, 4, 7
local WIDTH = PER_ROW * (SIZE + GAP)
local TRINKETS = { 13, 14 }
local HEALTHSTONE = 5512

local tab = 'abilities'
local buttons, tabs = {}, {}

-- The entries of the current tab.
local function Entries()
	local list = {}
	if tab == 'abilities' then
		for _, spell in ipairs(ns.Spells()) do
			list[#list + 1] = { kind = 'spell', id = spell.id }
		end
	elseif tab == 'shared' then
		return list
	elseif tab == 'items' then
		for _, slot in ipairs(TRINKETS) do
			list[#list + 1] = { kind = 'trinket', slot = slot }
		end
		local seen = { [HEALTHSTONE] = true }
		list[#list + 1] = { kind = 'item', id = HEALTHSTONE }
		for bag = 0, NUM_BAG_SLOTS or 4 do
			for slot = 1, GetContainerNumSlots(bag) or 0 do
				local id = GetContainerItemID(bag, slot)
				if id and not seen[id] and GetItemSpell(id) then
					seen[id] = true
					list[#list + 1] = { kind = 'item', id = id }
				end
			end
		end
	elseif tab == 'procs' then
		for _, proc in ipairs(ns.Procs()) do
			list[#list + 1] = { kind = 'buff', id = proc.id, learned = proc.learned }
		end
	end
	return list
end

local scroll, child = O.Scroll(window, WIDTH, 400)
scroll:SetPoint('TOPLEFT', 14, -68)
scroll:SetPoint('BOTTOMLEFT', window, 'BOTTOMLEFT', 14, 92)

-- Can it be taken off the list (right click, then the menu)? (Procs, and the abilities you added by id.)
local function Removable(entry)
	if entry.kind == 'buff' then
		return true
	end
	return entry.kind == 'spell' and ns.db.abilities[entry.id] or false
end

local function Button(index)
	local button = buttons[index]
	if not button then
		button = CreateFrame('Button', nil, child)
		button:SetSize(SIZE, SIZE)
		button:SetPoint('TOPLEFT', ((index - 1) % PER_ROW) * (SIZE + GAP), -math.floor((index - 1) / PER_ROW) * (SIZE + GAP))
		button.texture = button:CreateTexture(nil, 'ARTWORK')
		button.texture:SetAllPoints()
		button.texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		button.hover = button:CreateTexture(nil, 'HIGHLIGHT')
		button.hover:SetAllPoints()
		button.hover:SetColorTexture(1, 1, 1, 0.15)
		button:RegisterForClicks('RightButtonUp')
		button:RegisterForDrag('LeftButton')
		button:SetScript('OnDragStart', function(self)
			O.StartDrag(self.entry)
		end)
		button:SetScript('OnDragStop', O.StopDrag)
		button:SetScript('OnEnter', function(self)
			O.Tooltip(self, self.entry, Removable(self.entry) and 'Right-click: menu' or nil)
		end)
		button:SetScript('OnLeave', function()
			GameTooltip:Hide()
		end)
		button:SetScript('OnClick', function(self)
			if not Removable(self.entry) then
				return
			end
			local entry = self.entry -- (the button may hold another one by the time of the choice)
			GameTooltip:Hide()
			O.OpenDrop(self, { { true, 'Remove from list' } }, nil, function()
				if entry.kind == 'buff' then
					ns.ForgetProc(entry.id)
				else
					ns.ForgetAbility(entry.id)
				end
			end)
		end)
		buttons[index] = button
	end
	return button
end

-- Below the list, on the Abilities and Procs tabs: add to it by spell id.
local add = CreateFrame('Frame', nil, window)
add:SetSize(WIDTH, 40)
add:SetPoint('TOPLEFT', scroll, 'BOTTOMLEFT', 0, -6)
add.label = O.Label(add, 'Spell ID:')
add.label:SetPoint('TOPLEFT', 0, -3)
add.box = O.EditBox(add, 80)
add.box:SetPoint('TOPLEFT', 60, 0)
add.preview = O.Label(add, '')
add.preview:SetPoint('TOPLEFT', 0, -24)
local function AddTyped()
	local id = tonumber(add.box:GetText())
	local name, new
	if tab == 'abilities' then
		name, new = ns.AddAbility(id)
	else
		name, new = ns.AddBuffID(id), true
	end
	if not name then
		add.preview:SetText('|cffff4040The game knows no spell with this ID.|r')
		return
	end
	add.box:SetText('')
	if not new then
		add.preview:SetText('|cffffd100Already in the list: ' .. name .. '|r')
	elseif tab == 'abilities' and not ns.Abilities.Has({ kind = 'spell', id = id }) then
		add.preview:SetText('|cffffd100Added. Hidden until you have it.|r')
	else
		add.preview:SetText('|cff33ff99Added: ' .. name .. '|r')
	end
end
add.button = O.Button(add, 'Add to list', 90, AddTyped)
add.button:SetPoint('LEFT', add.box, 'RIGHT', 8, 0)
add.box:SetScript('OnEnterPressed', function(self)
	self:ClearFocus()
	AddTyped()
end)
add.box:SetScript('OnTextChanged', function(self)
	local id = tonumber(self:GetText())
	local name = id and GetSpellInfo(id)
	if name then
		add.preview:SetText('|T' .. tostring(GetSpellTexture(id)) .. ':16|t ' .. name)
	elseif self:GetText() ~= '' then
		add.preview:SetText('|cff999999(no such spell)|r')
	end
end)
add:Hide()
O.paletteAdd = add

-- The shared groups: a box each, with its icons and the two ways to add it.
local ROW_HEIGHT = 74
local SCOPE = { spec = 'this spec', class = 'this class', account = 'account' }
local rows = {}
local none = O.Label(child, 'No shared groups yet.\nUse the "Not shared" list on a group to share it.', 'GameFontDisable')
none:SetPoint('TOPLEFT', 4, -6)
none:Hide()

-- Deleting a shared group takes it from everyone: asked twice. The buttons change sides at the second question, so a
-- double click cannot answer both.
local ask
local function Question(step)
	ask.step = step
	local name = ask.group.name
	if step == 1 then
		ask.head:SetText('DELETE FOR EVERYONE?')
		ask.text:SetText('"' .. name .. '" is a SHARED group.\n\nDeleting it removes it from EVERY character that uses it, '
			.. 'on the whole account.\n\nCopies made with "Add copy" stay. To keep it here, click Cancel and use "Add copy" '
			.. 'first.')
		ask.yes:SetText('Continue')
	else
		ask.head:SetText('LAST WARNING')
		ask.text:SetText('"' .. name .. '" will be deleted for ALL your characters.\n\nTHIS CANNOT BE UNDONE.')
		ask.yes:SetText('Delete for everyone')
	end
	ask.yes:ClearAllPoints()
	ask.no:ClearAllPoints()
	ask.yes:SetPoint(step == 1 and 'BOTTOMLEFT' or 'BOTTOMRIGHT', step == 1 and 24 or -24, 16)
	ask.no:SetPoint(step == 1 and 'BOTTOMRIGHT' or 'BOTTOMLEFT', step == 1 and -24 or 24, 16)
end

local function AskDelete(group)
	O.ClosePopups()
	if not ask then
		ask = CreateFrame('Button', nil, window) -- (the dark cover: it takes the clicks)
		ask:Hide()
		ask:SetFrameStrata('FULLSCREEN_DIALOG')
		ask:SetAllPoints(UIParent)
		local shade = ask:CreateTexture(nil, 'BACKGROUND')
		shade:SetAllPoints()
		shade:SetColorTexture(0, 0, 0, 0.65)
		local box = O.Box(CreateFrame('Frame', nil, ask), 1)
		box:SetSize(420, 220)
		box:SetPoint('CENTER', window, 'CENTER')
		box:EnableMouse(true)
		ask.head = O.Label(box, '', 'GameFontNormalLarge')
		ask.head:SetPoint('TOP', 0, -16)
		ask.head:SetTextColor(1, 0.2, 0.2)
		ask.text = O.Label(box, '', 'GameFontHighlight')
		ask.text:SetPoint('TOPLEFT', 20, -46)
		ask.text:SetWidth(380)
		ask.yes = O.Button(box, '', 170, function()
			if ask.step == 1 then
				Question(2)
			else
				ask:Hide()
				ns.DeleteShared(ask.group.shareID)
			end
		end)
		ask.no = O.Button(box, 'Cancel', 140, function()
			ask:Hide()
		end)
		O.deleteBox = ask
	end
	ask.group = group
	Question(1)
	ask:Show()
end

local function Row(index)
	local row = rows[index]
	if not row then
		row = O.Box(CreateFrame('Frame', nil, child), 0.6)
		row:SetSize(WIDTH - 4, ROW_HEIGHT - 6)
		row:SetPoint('TOPLEFT', 2, -2 - (index - 1) * ROW_HEIGHT)
		row.name = O.Label(row, '', 'GameFontNormalSmall')
		row.name:SetPoint('TOPLEFT', 6, -5)
		row.name:SetWidth(WIDTH - 44)
		row.name:SetWordWrap(false)
		row.icons = {}
		for i = 1, 12 do
			local icon = row:CreateTexture(nil, 'ARTWORK')
			icon:SetSize(18, 18)
			icon:SetPoint('TOPLEFT', 6 + (i - 1) * 21, -20)
			icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			row.icons[i] = icon
		end
		row.universal = O.Button(row, 'Add universal', 120, function()
			ns.AddShared(row.id, true)
		end)
		row.universal:SetPoint('BOTTOMLEFT', 6, 5)
		row.copy = O.Button(row, 'Add copy', 100, function()
			ns.AddShared(row.id, false)
		end)
		row.copy:SetPoint('LEFT', row.universal, 'RIGHT', 8, 0)
		row.remove = O.Button(row, 'X', 22, function()
			AskDelete(row.group)
		end)
		row.remove:SetHeight(16)
		row.remove:SetPoint('TOPRIGHT', -3, -3)
		row.remove:SetScript('OnEnter', function(self)
			GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
			GameTooltip:SetText('Delete this shared group for everyone')
			GameTooltip:Show()
		end)
		row.remove:SetScript('OnLeave', function()
			GameTooltip:Hide()
		end)
		rows[index] = row
	end
	return row
end

local function RefreshShared()
	local list = tab == 'shared' and ns.SharedList() or {}
	for index, group in ipairs(list) do
		local row = Row(index)
		row.id, row.group = group.shareID, group
		row.name:SetText(group.name .. '  |cff999999' .. O.KINDS[group.kind] .. ', ' .. SCOPE[group.scope] .. '|r')
		local doubles = group.kind == 'ability' and ns.Abilities.Doubles(group.items) or {}
		for i, texture in ipairs(row.icons) do
			local item = group.items[i]
			if item then
				texture:SetTexture(doubles[item] and O.OwnTexture(item.id) or O.Texture(item))
			end
			texture:SetShown(item ~= nil)
		end
		local linked = ns.Linked(group.shareID)
		row.universal:SetEnabled(not linked)
		row.universal:SetText(linked and 'Added' or 'Add universal')
		row:Show()
	end
	for index = #list + 1, #rows do
		rows[index]:Hide()
	end
	none:SetShown(tab == 'shared' and #list == 0)
	return #list
end
O.sharedRows = rows

function O.RefreshPalette()
	local list = Entries()
	for index, entry in ipairs(list) do
		local button = Button(index)
		button.entry = entry
		button.texture:SetTexture(O.Texture(entry))
		button:Show()
	end
	for index = #list + 1, #buttons do
		buttons[index]:Hide()
	end
	local shared = RefreshShared()
	if tab == 'shared' then
		child:SetHeight(math.max(1, shared) * ROW_HEIGHT)
	else
		child:SetHeight(math.max(1, math.ceil(#list / PER_ROW)) * (SIZE + GAP))
	end
	add:SetShown(tab == 'abilities' or tab == 'procs')
	for key, button in pairs(tabs) do
		local on = key == tab
		button.back:SetShown(on)
		button.mark:SetShown(on)
		if on then
			button.text:SetTextColor(1, 0.82, 0)
		else
			button.text:SetTextColor(0.6, 0.6, 0.6)
		end
	end
end

function O.ShowTab(key)
	if key ~= tab then
		add.box:SetText('')
		add.preview:SetText('') -- (what was said belongs to the other list)
	end
	tab = key
	O.RefreshPalette()
end

-- The tabs: flat headers on one line, the open one lit and underlined, so they do not look like the buttons beside them.
local function Tab(words, width, onClick)
	local button = CreateFrame('Button', nil, window)
	button:SetSize(width, 22)
	button:SetScript('OnClick', onClick)
	button.back = button:CreateTexture(nil, 'BACKGROUND')
	button.back:SetAllPoints()
	button.back:SetColorTexture(1, 1, 1, 0.08)
	local hover = button:CreateTexture(nil, 'HIGHLIGHT')
	hover:SetAllPoints()
	hover:SetColorTexture(1, 1, 1, 0.08)
	button.mark = button:CreateTexture(nil, 'ARTWORK')
	button.mark:SetPoint('BOTTOMLEFT')
	button.mark:SetPoint('BOTTOMRIGHT')
	button.mark:SetHeight(2)
	button.mark:SetColorTexture(1, 0.82, 0, 1)
	button.text = O.Label(button, words, 'GameFontNormal')
	button.text:SetPoint('CENTER', 0, 1)
	return button
end

local x = 14
for _, info in ipairs({ { 'abilities', 'Abilities', 70 }, { 'items', 'Items', 52 }, { 'procs', 'Procs', 52 },
	{ 'shared', 'Shared Groups', 108 } }) do
	local button = Tab(info[2], info[3], function()
		O.ShowTab(info[1])
	end)
	button:SetPoint('TOPLEFT', x, -38)
	tabs[info[1]] = button
	x = x + info[3] + 2
end
local line = window:CreateTexture(nil, 'ARTWORK')
line:SetPoint('TOPLEFT', 14, -60)
line:SetSize(x - 16, 1)
line:SetColorTexture(1, 1, 1, 0.25)

O.paletteButtons = buttons
