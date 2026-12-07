--[[ The right side of the editor: your groups. The arrow of a group folds it into one line. The list next to "Delete" says who it is shared with.
Each has its name, direction, slot size, scale and gap, and the strip of its
icons: drop icons there (or on its box on screen), drag them to reorder, drag them away to remove them. Right-click an
icon for its options. --]]

local ns = SmokedAuras
local O = ns.Options
local window = O.window

local WIDTH = 700
local SIZE, GAP = 34, 4
local PER_ROW = math.floor((WIDTH - 16) / (SIZE + GAP))
local HEAD = 96 -- of a group's panel: name and buttons, sliders, the tip
local FOLDED = 36 -- the height of a folded group: one line

local panels = {}
O.panels = panels
local AskName -- (the small box for a new name, further down)

O.KINDS = { ability = 'abilities', buff = 'buffs', alert = 'alerts' }
O.TAKES = {
	ability = 'an ability group takes abilities and items only.',
	buff = 'a buff group takes buffs and spells only.',
	alert = 'an alert group is filled by spell ID, in its list.',
}

-- "Add new...": the three kinds of group, each with what it is for.
local NEW = {
	{ 'ability', 'Ability group', 'Your cooldowns, with the time of their buffs.' },
	{ 'buff', 'Buff group', 'Buffs on you, from anyone. Only the active ones show.' },
	{ 'alert', 'Alert group', 'Warnings with words and sound, for dungeons and raids.' },
}
local newMenu
local function OpenNew(owner)
	if not newMenu then
		newMenu = O.Box(CreateFrame('Frame', nil, window))
		newMenu:Hide()
		O.CloseOutside(newMenu)
		newMenu:SetClampedToScreen(true)
		newMenu:SetSize(438, #NEW * 34 + 8)
		newMenu.items = {}
		for i, kind in ipairs(NEW) do
			local item = CreateFrame('Button', nil, newMenu)
			item:SetSize(430, 32)
			item:SetPoint('TOPLEFT', 4, -4 - (i - 1) * 34)
			local hover = item:CreateTexture(nil, 'HIGHLIGHT')
			hover:SetAllPoints()
			hover:SetColorTexture(1, 1, 1, 0.12)
			local name = O.Label(item, kind[2], 'GameFontNormal')
			name:SetPoint('LEFT', 6, 0)
			local words = O.Label(item, kind[3])
			words:SetPoint('LEFT', 108, 0)
			words:SetWidth(318)
			words:SetJustifyH('LEFT')
			item:SetScript('OnClick', function()
				newMenu:Hide()
				ns.NewGroup(kind[1])
			end)
			newMenu.items[i] = item
		end
		O.newMenu = newMenu
	end
	if newMenu:IsShown() then
		newMenu:Hide()
		return
	end
	O.ClosePopups()
	newMenu:ClearAllPoints()
	newMenu:SetPoint('TOPLEFT', owner, 'BOTTOMLEFT', 0, -2)
	newMenu:Show()
end
local addNew = O.Button(window, 'Add new...', 122, OpenNew)
addNew:SetPoint('TOPLEFT', 316, -40)
O.newButton = addNew

-- "Copy from spec": for each other specialisation that has groups, "all of them" and then each group on its own.
local copyMenu
local function SpecName(id)
	local name = GetSpecializationInfoByID and select(2, GetSpecializationInfoByID(id))
	return name or (id == 0 and 'No specialisation') or ('Spec ' .. id)
end

-- The lines of the menu: { text, spec, only (nil = all), off (a shared group this specialisation has already) }.
local function CopyChoices()
	local specs = {}
	for id, spec in pairs(ns.db.specs) do
		if id ~= ns.SpecID() and #spec.groups > 0 then
			specs[#specs + 1] = id
		end
	end
	table.sort(specs)
	local choices = {}
	for _, id in ipairs(specs) do
		local groups = {}
		for i, entry in ipairs(ns.db.specs[id].groups) do
			local group = entry
			if entry.ref then
				group = ns.account.shared[entry.ref] -- (deleted for everyone: not offered)
			end
			if group then
				local off = entry.ref and ns.Linked(entry.ref)
				groups[#groups + 1] = { text = group.name .. (off and ' (here already)' or ''), spec = id, only = i,
					off = off }
			end
		end
		if #groups > 0 then
			choices[#choices + 1] = { text = '|cff33ff99' .. SpecName(id) .. ': all (' .. #groups .. ')|r', spec = id }
			for _, line in ipairs(groups) do
				choices[#choices + 1] = line
			end
		end
	end
	return choices
end

local function OpenCopy(owner)
	if not copyMenu then
		copyMenu = O.Box(CreateFrame('Frame', nil, window))
		copyMenu:Hide()
		O.CloseOutside(copyMenu)
		copyMenu:SetClampedToScreen(true)
		copyMenu.items = {}
		O.copyMenu = copyMenu
	end
	if copyMenu:IsShown() then
		copyMenu:Hide()
		return
	end
	O.ClosePopups()
	local choices = CopyChoices()
	if #choices == 0 then
		ns.Print('no other specialisation has groups yet.')
		return
	end
	for i, choice in ipairs(choices) do
		local item = copyMenu.items[i]
		if not item then
			item = O.Button(copyMenu, '', 230, function(self)
				copyMenu:Hide()
				ns.CopySpec(self.spec, self.only)
			end)
			copyMenu.items[i] = item
		end
		-- (a single group sits a little to the right of its specialisation)
		item:ClearAllPoints()
		item:SetPoint('TOPLEFT', choice.only and 18 or 4, -4 - (i - 1) * 22)
		item:SetWidth(choice.only and 216 or 230)
		item.spec, item.only = choice.spec, choice.only
		item:SetText(choice.text)
		item:SetEnabled(not choice.off)
		item:Show()
	end
	for i = #choices + 1, #copyMenu.items do
		copyMenu.items[i]:Hide()
	end
	copyMenu:SetSize(238, #choices * 22 + 8)
	copyMenu:ClearAllPoints()
	copyMenu:SetPoint('TOPRIGHT', owner, 'BOTTOMRIGHT', 0, -2)
	copyMenu:Show()
end
local copy = O.Button(window, 'Copy from spec...', 112, OpenCopy)
O.copyButton = copy
copy:SetPoint('TOPRIGHT', -32, -40) -- (its right side under that of "Import string", Share.lua)

local scroll, child = O.Scroll(window, WIDTH, 460)
scroll:SetPoint('TOPLEFT', 316, -68)
scroll:SetPoint('BOTTOMLEFT', window, 'BOTTOMLEFT', 316, 32)
local empty = O.Label(child, 'No groups yet. Make one with "Add new..." above.', 'GameFontDisable')
empty:SetPoint('TOPLEFT', 8, -10)

-- The options of one icon -------------------------------------------------------------------------------------------

local options
local function OptionsBox()
	if options then
		return options
	end
	options = O.Box(CreateFrame('Frame', nil, window))
	options:Hide()
	O.CloseOutside(options)
	options:SetWidth(260)
	options.title = O.Label(options, '', 'GameFontNormal')
	options.title:SetPoint('TOPLEFT', 10, -10)
	options.close = CreateFrame('Button', nil, options, 'UIPanelCloseButton')
	options.close:SetPoint('TOPRIGHT', 2, 2)
	local function Set(key, value)
		local item = options.item
		-- (the default is not saved)
		if value == ns.ItemDefaults[key] then
			item[key] = nil
		else
			item[key] = value
		end
		ns.Refresh()
	end
	options.grey = O.Check(options, 'Grey while on cooldown', function(on)
		Set('greyCooldown', on)
	end)
	options.ready = O.Check(options, 'Glow when it is ready again for', function(on)
		Set('readyGlow', on)
	end)
	options.readyLabel = O.Label(options, 'seconds (0: until used)')
	options.readyTime = O.EditBox(options, 40, function(text)
		Set('readyTime', math.max(0, tonumber(text) or ns.ItemDefaults.readyTime))
		options.readyTime:SetText(ns.Option(options.item, 'readyTime'))
	end)
	options.buffGlow = O.Check(options, 'Glow while the buff is up', function(on)
		Set('buffGlow', on)
	end)
	options.debuff = O.Check(options, 'Track debuff on target', function(on)
		Set('trackDebuff', on)
	end)
	options.lines = {}
	for i = 1, 2 do
		local line = options:CreateTexture(nil, 'ARTWORK')
		line:SetColorTexture(1, 1, 1, 0.2)
		line:SetSize(240, 1)
		options.lines[i] = line
	end
	options.buffLabel = O.Label(options, 'Buff / debuff spell ID (empty: automatic)')
	options.buffID = O.EditBox(options, 70, function(text)
		local id = tonumber(text)
		options.item.buffID = id and GetSpellInfo(id) and id or nil
		options.buffID:SetText(options.item.buffID or '')
		ns.Refresh()
	end)
	-- (a number typed and left without Enter counts too)
	for _, box in ipairs({ options.readyTime, options.buffID }) do
		local save = box:GetScript('OnEnterPressed')
		box:SetScript('OnEditFocusLost', function(self)
			if options.item then
				save(self)
			end
		end)
	end
	options.remove = O.Button(options, 'Remove from the group', 170, function()
		options:Hide()
		ns.Remove(options.group, options.item)
	end)
	O.optionsBox = options
	return options
end

function O.OpenOptions(owner, group, item)
	local box = OptionsBox()
	box.group, box.item = group, item
	local name
	if item.kind == 'item' then
		name = GetItemInfo(item.id) or ('Item ' .. item.id)
	elseif item.kind == 'trinket' then
		name = 'Trinket ' .. (item.slot - 12)
	else
		name = GetSpellInfo(item.id) or ('Spell ' .. item.id)
	end
	box.title:SetText(name)
	local ability = group.kind == 'ability'
	local y = -34
	local function Put(widget, x, height, lower)
		widget:ClearAllPoints()
		widget:SetPoint('TOPLEFT', box, 'TOPLEFT', x, y - (lower or 0))
		widget:Show()
		y = y - (height or 0)
	end
	for _, widget in ipairs({ box.grey, box.ready, box.readyLabel, box.readyTime, box.debuff, box.buffLabel, box.buffID,
		box.lines[1], box.lines[2] }) do
		widget:Hide()
	end
	if ability then
		Put(box.grey, 8, 26)
		Put(box.lines[1], 10, 7)
		Put(box.ready, 8, 26)
		Put(box.readyTime, 40)
		Put(box.readyLabel, 90, 24, 4) -- (level with the number box)
		Put(box.buffGlow, 8, 28)
		Put(box.lines[2], 10, 7)
		if item.kind == 'spell' then
			Put(box.debuff, 8, 28)
			box.debuff:SetChecked(ns.Option(item, 'trackDebuff'))
		end
		Put(box.buffLabel, 12, 16)
		Put(box.buffID, 16, 28)
		box.grey:SetChecked(ns.Option(item, 'greyCooldown'))
		box.ready:SetChecked(ns.Option(item, 'readyGlow'))
		box.readyTime:SetText(ns.Option(item, 'readyTime'))
		box.buffID:SetText(item.buffID or '')
		box.buffGlow.text:SetText('Glow while the buff is up')
	else
		Put(box.buffGlow, 8, 30)
		box.buffGlow.text:SetText('Glow while it is on you')
	end
	box.buffGlow:SetChecked(ns.Option(item, 'buffGlow'))
	Put(box.remove, 40, 28)
	box:SetHeight(-y + 4)
	box:ClearAllPoints()
	box:SetPoint('TOPLEFT', owner, 'BOTTOMLEFT', -20, -4)
	box:Show()
end

-- The drop-down lists of a group (sharing, direction): every choice is seen before one is taken ----------------------

local SHARE = {
	{ false, 'Not shared', 'Not shared' },
	{ 'spec', 'Share: spec', 'Characters of this spec' },
	{ 'class', 'Share: class', 'Characters of this class' },
	{ 'account', 'Share: account', 'The whole account' },
}
local DIRECTION = {
	{ 'h', 'Horizontal', 'Horizontal' },
	{ 'v', 'Vertical', 'Vertical' },
}

local function Choice(list, value)
	for _, choice in ipairs(list) do
		if choice[1] == value then
			return choice
		end
	end
	return list[1]
end

local dropMenu
local function OpenDrop(owner, list, value, pick)
	if not dropMenu then
		dropMenu = O.Box(CreateFrame('Frame', nil, window))
		dropMenu:Hide()
		O.CloseOutside(dropMenu)
		dropMenu:SetClampedToScreen(true) -- (a long list near the bottom stays in sight)
		dropMenu.items = {}
		O.dropMenu = dropMenu
	end
	local again = dropMenu:IsShown() and dropMenu.owner == owner
	O.ClosePopups()
	if again then
		return
	end
	dropMenu.owner, dropMenu.pick = owner, pick
	for i, choice in ipairs(list) do
		local item = dropMenu.items[i]
		if not item then
			item = O.Button(dropMenu, '', 190, function(self)
				dropMenu:Hide()
				dropMenu.pick(self.value)
			end)
			item:SetPoint('TOPLEFT', 4, -4 - (i - 1) * 22)
			dropMenu.items[i] = item
		end
		item.value = choice[1]
		-- (the one in force: green)
		local words = choice[3] or choice[2]
		item:SetText(choice[1] == value and ('|cff33ff99' .. words .. '|r') or words)
		item:Show()
	end
	for i = #list + 1, #dropMenu.items do
		dropMenu.items[i]:Hide()
	end
	dropMenu:SetSize(198, #list * 22 + 8)
	dropMenu:ClearAllPoints()
	dropMenu:SetPoint('TOPLEFT', owner, 'BOTTOMLEFT', 0, -2)
	dropMenu:Show()
end

-- A button with a small arrow pointing down: it opens a list.
local function DropButton(parent, width, onClick)
	local button = O.Button(parent, '', width, onClick)
	local arrow = button:CreateTexture(nil, 'OVERLAY')
	arrow:SetTexture([[Interface\ChatFrame\ChatFrameExpandArrow]])
	arrow:SetSize(10, 10)
	arrow:SetPoint('RIGHT', -3, 0)
	arrow:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
	return button
end

O.OpenDrop, O.DropButton = OpenDrop, DropButton -- (AlertEditor.lua)

-- "Not shared" cuts the group off from the shared one: asked first, in a box that holds the rest of the screen.
local confirm
local function AskUnshare(group)
	if not confirm then
		confirm = CreateFrame('Button', nil, window) -- (the dark cover: it takes the clicks)
		confirm:Hide()
		confirm:SetFrameStrata('FULLSCREEN_DIALOG')
		confirm:SetAllPoints(UIParent)
		local shade = confirm:CreateTexture(nil, 'BACKGROUND')
		shade:SetAllPoints()
		shade:SetColorTexture(0, 0, 0, 0.5)
		local box = O.Box(CreateFrame('Frame', nil, confirm))
		box:SetSize(360, 170)
		box:SetPoint('CENTER', window, 'CENTER')
		box:EnableMouse(true)
		confirm.title = O.Label(box, '', 'GameFontNormal')
		confirm.title:SetPoint('TOPLEFT', 16, -14)
		confirm.text = O.Label(box, 'This specialisation gets its own copy, disconnected from the shared group: your '
			.. 'changes no longer reach the others, and theirs no longer reach you.\n\nThe group is no longer offered in '
			.. '"Shared Groups". Characters who already added it keep it.', 'GameFontHighlightSmall')
		confirm.text:SetPoint('TOPLEFT', 16, -38)
		confirm.text:SetWidth(328)
		confirm.yes = O.Button(box, 'Stop sharing', 130, function()
			confirm:Hide()
			ns.SetShare(confirm.group, nil)
		end)
		confirm.yes:SetPoint('BOTTOMLEFT', 40, 14)
		confirm.no = O.Button(box, 'Cancel', 130, function()
			confirm:Hide()
		end)
		confirm.no:SetPoint('BOTTOMRIGHT', -40, 14)
		O.confirm = confirm
	end
	confirm.group = group
	confirm.title:SetText('Stop sharing "' .. group.name .. '"?')
	confirm:Show()
end

local function PickShare(group, scope)
	if scope then
		ns.SetShare(group, scope)
	elseif group.shareID then
		AskUnshare(group)
	end
end

-- The menu of a box on screen (right-click it): where the group stands, from the centre of the screen ------------------

local placeMenu

-- A typed or chosen place, held to the screen. `x`, `y`: nil (or not a number) keeps the one the group has.
local function MoveTo(group, x, y)
	local function Held(value, old, size)
		value = tonumber(value)
		if not value then
			return old
		end
		local half = math.floor((size or 0) / 2)
		value = math.floor(value + 0.5)
		return half > 0 and math.max(-half, math.min(half, value)) or value
	end
	group.x = Held(x, group.x, UIParent:GetWidth())
	group.y = Held(y, group.y, UIParent:GetHeight())
	ns.Refresh()
	placeMenu.x:SetText(tostring(group.x))
	placeMenu.y:SetText(tostring(group.y))
end

local function PlaceMenu()
	if placeMenu then
		return placeMenu
	end
	placeMenu = O.Box(CreateFrame('Frame', nil, window))
	placeMenu:Hide()
	O.CloseOutside(placeMenu)
	placeMenu:SetSize(190, 156)
	placeMenu:SetClampedToScreen(true)
	placeMenu.title = O.Label(placeMenu, '', 'GameFontNormalSmall')
	placeMenu.title:SetPoint('TOPLEFT', 12, -10)
	placeMenu.horizontal = O.Button(placeMenu, 'Centre horizontally', 166, function()
		MoveTo(placeMenu.group, 0, nil)
	end)
	placeMenu.horizontal:SetPoint('TOPLEFT', 12, -26)
	placeMenu.vertical = O.Button(placeMenu, 'Centre vertically', 166, function()
		MoveTo(placeMenu.group, nil, 0)
	end)
	placeMenu.vertical:SetPoint('TOPLEFT', 12, -50)
	local function Apply()
		MoveTo(placeMenu.group, placeMenu.x:GetText(), placeMenu.y:GetText())
	end
	for i, key in ipairs({ 'x', 'y' }) do
		local label = O.Label(placeMenu, key:upper() .. ':')
		label:SetPoint('TOPLEFT', 14, -82 - (i - 1) * 24)
		local box = O.EditBox(placeMenu, 100, Apply)
		box:SetPoint('TOPLEFT', 42, -79 - (i - 1) * 24)
		placeMenu[key] = box
	end
	-- (Tab goes from one box to the other)
	placeMenu.x:SetScript('OnTabPressed', function()
		placeMenu.y:SetFocus()
	end)
	placeMenu.y:SetScript('OnTabPressed', function()
		placeMenu.x:SetFocus()
	end)
	placeMenu.note = O.Label(placeMenu, 'From the screen centre. Press Enter.', 'GameFontDisableSmall')
	placeMenu.note:SetPoint('TOPLEFT', 12, -134)
	O.placeMenu = placeMenu
	return placeMenu
end

--- Opens the menu at the mouse.
function O.OpenPlaceMenu(group)
	if not group then
		return
	end
	O.ClosePopups()
	local menu = PlaceMenu()
	menu.group = group
	menu.title:SetText(group.name)
	menu.x:SetText(tostring(group.x))
	menu.y:SetText(tostring(group.y))
	local x, y = GetCursorPosition()
	local scale = menu:GetEffectiveScale()
	menu:ClearAllPoints()
	menu:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', x / scale, y / scale)
	menu:Show()
end
ns.OnPlaceMenu = O.OpenPlaceMenu

function O.ClosePopups()
	if newMenu then
		newMenu:Hide()
	end
	if placeMenu then
		placeMenu:Hide()
	end
	if options then
		options:Hide()
	end
	if copyMenu then
		copyMenu:Hide()
	end
	if O.shareBox then
		O.shareBox:Hide()
	end
	if dropMenu then
		dropMenu:Hide()
	end
	if O.confirm then
		O.confirm:Hide()
	end
	if O.presetBox then
		O.presetBox:Hide()
	end
	if O.deleteBox then
		O.deleteBox:Hide()
	end
	if O.renameBox then
		O.renameBox:Hide()
	end
end

-- Renaming: a small box, so that a name does not change by a stray click or key.
local renameBox
local function SaveName()
	local text = (renameBox.edit:GetText() or ''):gsub('|', ''):match('^%s*(.-)%s*$')
	renameBox:Hide()
	if text ~= '' and text ~= renameBox.group.name then
		renameBox.group.name = text
		ns.Changed()
	end
end

function AskName(group)
	O.ClosePopups()
	if not renameBox then
		renameBox = CreateFrame('Button', nil, window) -- (the dark cover: it takes the clicks)
		renameBox:Hide()
		renameBox:SetFrameStrata('FULLSCREEN_DIALOG')
		renameBox:SetAllPoints(UIParent)
		local shade = renameBox:CreateTexture(nil, 'BACKGROUND')
		shade:SetAllPoints()
		shade:SetColorTexture(0, 0, 0, 0.5)
		local box = O.Box(CreateFrame('Frame', nil, renameBox), 1)
		box:SetSize(320, 124)
		box:SetPoint('CENTER', window, 'CENTER')
		box:EnableMouse(true)
		local title = O.Label(box, 'Rename the group', 'GameFontNormal')
		title:SetPoint('TOPLEFT', 16, -12)
		renameBox.edit = O.EditBox(box, 280, SaveName)
		renameBox.edit:SetPoint('TOPLEFT', 22, -34)
		renameBox.edit:SetMaxLetters(60)
		renameBox.edit:SetScript('OnEscapePressed', function()
			renameBox:Hide()
		end)
		renameBox.note = O.Label(box, '', 'GameFontDisableSmall')
		renameBox.note:SetPoint('TOPLEFT', 16, -64)
		renameBox.note:SetWidth(290)
		renameBox.save = O.Button(box, 'Save', 100, SaveName)
		renameBox.save:SetPoint('BOTTOMLEFT', 40, 12)
		renameBox.cancel = O.Button(box, 'Cancel', 100, function()
			renameBox:Hide()
		end)
		renameBox.cancel:SetPoint('BOTTOMRIGHT', -40, 12)
		O.renameBox = renameBox
	end
	renameBox.group = group
	renameBox.note:SetText(group.shareID and 'A shared group: the new name is seen by everyone who uses it.' or '')
	renameBox:Show()
	renameBox.edit:SetText(group.name)
	renameBox.edit:SetFocus()
	renameBox.edit:HighlightText()
end

-- A group's panel ---------------------------------------------------------------------------------------------------

local function Slot(panel, index)
	local slot = panel.slots[index]
	if not slot then
		slot = CreateFrame('Button', nil, panel.strip)
		slot:SetSize(SIZE, SIZE)
		slot:SetPoint('TOPLEFT', 2 + ((index - 1) % PER_ROW) * (SIZE + GAP), -2 - math.floor((index - 1) / PER_ROW) * (SIZE + GAP))
		slot.texture = slot:CreateTexture(nil, 'ARTWORK')
		slot.texture:SetAllPoints()
		slot.texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		slot.hover = slot:CreateTexture(nil, 'HIGHLIGHT')
		slot.hover:SetAllPoints()
		slot.hover:SetColorTexture(1, 1, 1, 0.15)
		slot:RegisterForClicks('RightButtonUp')
		slot:RegisterForDrag('LeftButton')
		slot:SetScript('OnDragStart', function(self)
			O.ClosePopups()
			O.StartDrag(self.item, panel.group)
		end)
		slot:SetScript('OnDragStop', O.StopDrag)
		slot:SetScript('OnClick', function(self)
			O.OpenOptions(self, panel.group, self.item)
		end)
		slot:SetScript('OnEnter', function(self)
			if self.double then
				O.Tooltip(self, { kind = 'own', id = self.item.id },
					'Another talent choice: on screen only when you pick it. Right-click: options. Drag away: remove.')
			else
				O.Tooltip(self, self.item, 'Right-click: options. Drag away: remove.')
			end
		end)
		slot:SetScript('OnLeave', function()
			GameTooltip:Hide()
		end)
		panel.slots[index] = slot
	end
	return slot
end

local function Panel(index)
	local panel = panels[index]
	if panel then
		return panel
	end
	panel = O.Box(CreateFrame('Frame', nil, child), 0.6)
	panel:SetWidth(WIDTH - 8)
	panel.slots = {}
	-- The arrow: pointing right the group is folded into one line, pointing down it is open.
	panel.fold = CreateFrame('Button', nil, panel)
	panel.fold:SetSize(22, 22)
	panel.fold:SetPoint('TOPLEFT', 4, -6)
	panel.fold.arrow = panel.fold:CreateTexture(nil, 'ARTWORK')
	panel.fold.arrow:SetTexture([[Interface\ChatFrame\ChatFrameExpandArrow]])
	panel.fold.arrow:SetAllPoints()
	panel.fold.hover = panel.fold:CreateTexture(nil, 'HIGHLIGHT')
	panel.fold.hover:SetAllPoints()
	panel.fold.hover:SetColorTexture(1, 1, 1, 0.15)
	panel.fold:SetScript('OnClick', function()
		panel.group.collapsed = (not panel.group.collapsed) or nil
		O.RefreshGroups()
	end)
	panel.name = O.Label(panel, '', 'GameFontNormal')
	panel.name:SetPoint('TOPLEFT', 34, -11)
	panel.name:SetWordWrap(false)
	panel.rename = CreateFrame('Button', nil, panel)
	panel.rename:SetSize(14, 14)
	panel.rename:SetPoint('LEFT', panel.name, 'RIGHT', 4, 0)
	panel.rename:SetNormalTexture([[Interface\Buttons\UI-OptionsButton]])
	panel.rename:SetHighlightTexture([[Interface\Buttons\UI-OptionsButton]])
	panel.rename:SetScript('OnClick', function()
		AskName(panel.group)
	end)
	panel.rename:SetScript('OnEnter', function(self)
		GameTooltip:SetOwner(self, 'ANCHOR_TOP')
		GameTooltip:SetText('Rename "' .. panel.group.name .. '"')
		GameTooltip:Show()
	end)
	panel.rename:SetScript('OnLeave', function()
		GameTooltip:Hide()
	end)
	panel.kind = O.Label(panel, '', 'GameFontDisableSmall')
	panel.kind:SetPoint('LEFT', panel.rename, 'RIGHT', 6, 0)
	-- (two clicks: the first asks)
	panel.delete = O.Button(panel, 'Delete', 70, function(self)
		if self.sure then
			self.sure = nil
			ns.DeleteGroup(panel.group)
		else
			self.sure = true
			self:SetText('Sure?')
		end
	end)
	panel.delete:SetPoint('TOPRIGHT', -6, -7)
	panel.share = DropButton(panel, 118, function(self)
		local group = panel.group
		OpenDrop(self, SHARE, group.scope or false, function(scope)
			PickShare(group, scope)
		end)
	end)
	local function Slider(title, key, min, max, step, x)
		local slider = O.Slider(panel, title, min, max, step, function(value)
			panel.group[key] = value
			ns.Refresh() -- (not a full redraw: the slider keeps being dragged)
		end)
		slider:SetPoint('TOPLEFT', x, -48) -- (a fourth place, x = 536: "Text size" of an alert group)
		return slider
	end
	panel.size = Slider('Slot size', 'size', 20, 64, 1, 20)
	panel.scale = Slider('Scale', 'scale', 0.5, 2, 0.05, 192)
	panel.gap = Slider('Gap', 'gap', 0, 20, 1, 364)
	-- (two clicks: the first asks)
	panel.centre = O.Button(panel, 'Re-center', 76, function(self)
		if self.sure then
			self.sure = nil
			self:SetText('Re-center')
			panel.group.x, panel.group.y = 0, 0
			ns.Refresh()
		else
			self.sure = true
			self:SetText('Sure?')
		end
	end)
	panel.direction = DropButton(panel, 90, function(self)
		local group = panel.group
		OpenDrop(self, DIRECTION, group.orientation == 'v' and 'v' or 'h', function(way)
			group.orientation = way
			ns.Changed()
		end)
	end)
	panel.export = O.Button(panel, 'Export', 56, function()
		O.OpenExport({ panel.group }) -- (Share.lua)
	end)
	-- (left to right: share, direction, re-center, export, remove)
	panel.export:SetPoint('RIGHT', panel.delete, 'LEFT', -4, 0)
	panel.centre:SetPoint('RIGHT', panel.export, 'LEFT', -4, 0)
	panel.direction:SetPoint('RIGHT', panel.centre, 'LEFT', -4, 0)
	panel.share:SetPoint('RIGHT', panel.direction, 'LEFT', -4, 0)
	panel.tip = O.Label(panel, '', 'GameFontDisableSmall')
	-- Add a buff straight into a buff group, by its id.
	panel.idLabel = O.Label(panel, 'Spell ID:')
	panel.idLabel:SetPoint('TOPLEFT', 10, -76)
	panel.idBox = O.EditBox(panel, 70)
	panel.idBox:SetPoint('TOPLEFT', 64, -73)
	local function AddID()
		local name = ns.AddBuffID(panel.idBox:GetText(), panel.group)
		if name then
			panel.idBox:SetText('')
			panel.idName:SetText('')
		else
			panel.idName:SetText('|cffff4040no such spell|r')
		end
	end
	panel.idBox:SetScript('OnEnterPressed', function(self)
		self:ClearFocus()
		AddID()
	end)
	panel.idBox:SetScript('OnTextChanged', function(self)
		local id = tonumber(self:GetText())
		local name = id and GetSpellInfo(id)
		panel.idName:SetText(name and ('|T' .. tostring(GetSpellTexture(id)) .. ':14|t ' .. name) or '')
	end)
	panel.idAdd = O.Button(panel, 'Add', 46, AddID)
	panel.idAdd:SetPoint('LEFT', panel.idBox, 'RIGHT', 6, 0)
	panel.idName = O.Label(panel, '')
	panel.idName:SetPoint('LEFT', panel.idAdd, 'RIGHT', 8, 0)
	panel.strip = CreateFrame('Frame', nil, panel)
	panel.strip:SetPoint('TOPLEFT', 4, -HEAD)
	panel.strip:SetWidth(WIDTH - 16)
	panel.strip.back = panel.strip:CreateTexture(nil, 'BACKGROUND')
	panel.strip.back:SetAllPoints()
	panel.strip.back:SetColorTexture(1, 1, 1, 0.05)
	panel.hint = O.Label(panel.strip, 'Drop icons here', 'GameFontDisableSmall')
	panel.hint:SetPoint('LEFT', 10, 0)
	panels[index] = panel
	return panel
end

-- Below an ability group: "Show buff duration on ability", one line with a checkbox for each of its icons that gives a
-- buff. Ticked: the button shows the buff and its time while it is up. Returns the height it takes.
local ROW = 22
local function BuffList(panel, group, top)
	panel.rows = panel.rows or {}
	local n = 0
	if group.kind == 'ability' then
		for _, item in ipairs(group.items) do
			local id = ns.BuffID(item)
			local name = id and GetSpellInfo(id)
			if name then
				n = n + 1
				local row = panel.rows[n]
				if not row then
					local index = n -- (n goes on counting: each box keeps its own line)
					row = O.Check(panel, '', function(on)
						local it = panel.rows[index].item
						if on then
							it.showBuff = nil -- (the default is not saved)
						else
							it.showBuff = false
						end
						ns.Refresh()
					end)
					panel.rows[n] = row
				end
				row.item = item
				local ability = item.kind == 'spell' and GetSpellInfo(ns.Current(item.id)) or nil
				local note = (ability and ability ~= name) and ('  |cff999999(' .. ability .. ')|r') or ''
				row.text:SetText('|T' .. tostring(GetSpellTexture(id)) .. ':16|t ' .. name .. note)
				row:SetChecked(ns.Option(item, 'showBuff'))
				row:ClearAllPoints()
				row:SetPoint('TOPLEFT', panel, 'TOPLEFT', 8, -(top + 18 + (n - 1) * ROW))
				row:Show()
			end
		end
	end
	for i = n + 1, #panel.rows do
		panel.rows[i]:Hide()
	end
	if not panel.listTitle then
		panel.listTitle = O.Label(panel, 'Show buff duration on ability', 'GameFontNormalSmall')
	end
	panel.listTitle:ClearAllPoints()
	panel.listTitle:SetPoint('TOPLEFT', panel, 'TOPLEFT', 10, -(top + 4))
	panel.listTitle:SetShown(n > 0)
	return n > 0 and (18 + n * ROW + 4) or 0
end

function O.RefreshGroups()
	-- (folded or gone: back to the few samples; an open alert list says its page again below)
	for group in pairs(ns.preview) do
		ns.preview[group] = nil
	end
	ns.Refresh()
	local groups = ns.GroupList()
	local there = {}
	for _, group in ipairs(groups) do
		there[group] = true
	end
	if copyMenu then
		copyMenu:Hide()
	end
	if dropMenu then
		dropMenu:Hide()
	end
	if O.confirm and not there[O.confirm.group] then
		O.confirm:Hide()
	end
	if O.renameBox and not there[O.renameBox.group] then
		O.renameBox:Hide()
	end
	if options and options:IsShown() and not (there[options.group] and ns.IndexOf(options.group, options.item)) then
		options:Hide()
	end
	if placeMenu and placeMenu.group and not there[placeMenu.group] then
		placeMenu:Hide() -- (deleted, or another specialisation now)
	end
	local y = 0
	for index, group in ipairs(groups) do
		local panel = Panel(index)
		panel.group = group
		local open = not group.collapsed
		panel.name:SetWidth(0)
		panel.name:SetText(group.name)
		-- (open, the share list needs the room: a long name is cut there)
		panel.name:SetWidth(math.min((panel.name:GetStringWidth() or 0) + 1, open and 150 or 230))
		local kind = O.KINDS[group.kind]
		local alert = group.kind == 'alert'
		kind = open and kind or (kind .. ' (' .. #group.items .. ')')
		-- (open, the share list says it)
		panel.kind:SetText((group.shareID and not open) and (kind .. '  |cff33ff99shared|r') or kind)
		panel.share:SetText(Choice(SHARE, group.scope or false)[2])
		panel.direction:SetText(Choice(DIRECTION, group.orientation or 'h')[2])
		panel.centre.sure = nil
		panel.centre:SetText('Re-center')
		if open then
			panel.fold.arrow:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0) -- (turned: pointing down)
		else
			panel.fold.arrow:SetTexCoord(0, 0, 0, 1, 1, 0, 1, 1)
		end
		for _, widget in ipairs({ panel.share, panel.size, panel.scale, panel.gap, panel.centre, panel.direction, panel.export, panel.strip }) do
			widget:SetShown(open)
		end
		panel.delete.sure = nil
		panel.delete:SetText(group.shareID and 'Remove' or 'Delete') -- (a shared one: only taken off this character)
		panel.size:Load(group.size)
		panel.scale:Load(group.scale)
		panel.gap:Load(group.gap)
		local buff = open and group.kind == 'buff'
		panel.idLabel:SetShown(buff)
		panel.idBox:SetShown(buff)
		panel.idAdd:SetShown(buff)
		panel.idName:SetShown(buff)
		-- (above the icons; a buff group has its "Spell ID" on the left of that line)
		panel.tip:ClearAllPoints()
		panel.tip:SetPoint(buff and 'TOPRIGHT' or 'TOPLEFT', buff and -8 or 10, -78)
		panel.tip:SetText('Right-click each ' .. group.kind .. ' for more options')
		panel.tip:SetShown(open)
		-- (an alert group has a list instead of a strip of icons)
		local icons = alert and 0 or #group.items
		panel.strip:SetShown(open and not alert)
		local doubles = group.kind == 'ability' and ns.Abilities.Doubles(group.items) or {}
		for i = 1, icons do
			local item = group.items[i]
			local slot = Slot(panel, i)
			slot.item = item
			-- (a talent choice you do not have now, answered by the game with the one you picked: its own picture)
			slot.double = doubles[item]
			slot.texture:SetTexture(slot.double and O.OwnTexture(item.id) or O.Texture(item))
			slot:Show()
		end
		for i = icons + 1, #panel.slots do
			panel.slots[i]:Hide()
		end
		panel.hint:SetShown(#group.items == 0)
		-- (always room for one more)
		local lines = math.floor(icons / PER_ROW) + 1
		local height = lines * (SIZE + GAP)
		panel.strip:SetHeight(height)
		-- (folded: no list either)
		height = height + BuffList(panel, open and group or { kind = 'folded' }, HEAD + height)
		local listed = O.AlertList(panel, open and alert and group or nil, HEAD - 4)
		if alert then
			height = listed
		end
		local tall = open and (HEAD + height + 6) or FOLDED
		panel:SetHeight(tall)
		panel:ClearAllPoints()
		panel:SetPoint('TOPLEFT', child, 'TOPLEFT', 2, -y - 2)
		panel:Show()
		y = y + tall + 8
	end
	for index = #groups + 1, #panels do
		panels[index].group = nil
		panels[index]:Hide()
	end
	empty:SetShown(#groups == 0)
	child:SetHeight(math.max(1, y))
end

-- Where in a strip the cursor is: the place an icon dropped there takes.
local function IndexAt(strip, count)
	local x, y = GetCursorPosition()
	local scale = strip:GetEffectiveScale()
	local left, top = strip:GetLeft(), strip:GetTop()
	if not (left and top and x) then
		return count + 1
	end
	x, y = x / scale - left - 2, top - 2 - y / scale
	local column = math.max(0, math.min(PER_ROW, math.floor(x / (SIZE + GAP) + 0.5)))
	local line = math.max(0, math.floor(y / (SIZE + GAP)))
	return math.max(1, math.min(count + 1, line * PER_ROW + column + 1))
end

--- An icon was let go. `from`: the group it came out of (nil: from the left side).
function O.Dropped(entry, from)
	-- On a group's strip in the window...
	for _, panel in ipairs(panels) do
		if panel.group and panel:IsShown() and MouseIsOver(panel) and MouseIsOver(scroll) then
			if not ns.Place(panel.group, entry, IndexAt(panel.strip, #panel.group.items), from) then
				ns.Print(O.TAKES[panel.group.kind])
			end
			return
		end
	end
	if MouseIsOver(window) then
		return -- (let go somewhere else in the window: nothing changes)
	end
	-- ... or on its box on screen.
	for _, frame in ipairs(ns.Groups.frames) do
		if frame.group and frame:IsShown() and MouseIsOver(frame) then
			ns.Place(frame.group, entry, nil, from)
			return
		end
	end
	if from then
		ns.Remove(from, entry) -- (dragged away: removed)
	end
end
