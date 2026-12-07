--[[ The list of an alert group: a few entries per page, with search. Each has its words (shown under the icon), its
sound, a button to take it off, and "Edit": whom the aura is on and whether it is a buff or a debuff (in the place of
the words, until "Done"). New ones are added by spell id. --]]

local ns = SmokedAuras
local O = ns.Options

local ROWS, ROW = 8, 44
local TOP = 82 -- above the first row
local HEIGHT = TOP + ROWS * ROW + 6

-- Sounds of the game (sound kit ids).
local SOUNDS = {
	{ nil, 'No sound' },
	{ 8959, 'Raid warning' },
	{ 12889, 'Alarm clock' },
	{ 9278, 'Alert' },
	{ 18019, 'Chime (Battle.net)' },
	{ 23404, 'Chime (quest done)' },
	{ 73280, 'Chime (order hall)' },
	{ 18871, 'Alarm clock 1' },
	{ 12197, 'Boss emote' },
	{ 37666, 'Boss whisper' },
}
local UNITS = { { 'player', 'On me' }, { 'target', 'On target' }, { 'boss1', 'On boss' } }
local TYPES = { { false, 'Debuff' }, { true, 'Buff' } }

local function NameIn(list, value)
	for _, choice in ipairs(list) do
		if choice[1] == value then
			return choice[2]
		end
	end
end

local function SoundName(sound)
	return NameIn(SOUNDS, sound) or ('Sound ' .. sound)
end

-- (a line break is typed as " / ")
local function ToBox(text)
	return ((text or ''):gsub('\n', ' / '))
end
local function FromBox(text)
	text = text:gsub('%s+/%s+', '\n')
	return text ~= '' and text or nil
end

local function NameOf(item)
	return item.name or GetSpellInfo(item.id) or ('Spell ' .. item.id)
end

local function Matches(item, search)
	if search == '' then
		return true
	end
	local all = NameOf(item) .. ' ' .. (item.text or '') .. ' ' .. item.id
	return all:lower():find(search, 1, true) ~= nil
end

local function Save(box)
	local item = box.item
	if item then
		local text = FromBox(box:GetText())
		if text ~= item.text then
			item.text = text
			ns.Refresh()
		end
	end
end

-- Changes whom an entry watches, or buff / debuff. Not into a twin of another entry of the group.
local function Change(list, item, unit, helpful)
	unit = unit ~= 'player' and unit or nil
	helpful = helpful or nil
	for _, other in ipairs(list.group.items) do
		if other ~= item and other.id == item.id and other.unit == unit and other.helpful == helpful then
			ns.Print('this group has that alert already.')
			return
		end
	end
	item.unit, item.helpful = unit, helpful
	ns.Changed()
end

local function Fill(list)
	local group = list.group
	local search = list.search:GetText():lower()
	local found = {}
	for _, item in ipairs(group.items) do
		if Matches(item, search) then
			found[#found + 1] = item
		end
	end
	local pages = math.max(1, math.ceil(#found / ROWS))
	list.page = math.max(1, math.min(list.page, pages))
	list.pageText:SetText(list.page .. ' / ' .. pages .. '  (' .. #found .. ')')
	-- The box on screen shows what this page lists.
	local page = {}
	for i = 1, ROWS do
		page[i] = found[(list.page - 1) * ROWS + i]
	end
	ns.preview[group] = page
	ns.Refresh()
	for i, row in ipairs(list.rows) do
		local item = found[(list.page - 1) * ROWS + i]
		if row.box.item ~= item then
			row.box:ClearFocus() -- (what was typed goes to the entry it was typed for)
		end
		row.item, row.box.item = item, item
		if item then
			local unit = item.unit == 'target' and 'target' or item.unit == 'boss1' and 'boss' or 'me'
			local roles = ''
			if item.roles then
				for _, role in ipairs({ 'TANK', 'HEALER', 'DAMAGER' }) do
					if item.roles[role] then
						roles = roles .. ', ' .. role:lower() .. ' only'
					end
				end
			end
			row.icon:SetTexture(GetSpellTexture(item.id))
			row.name:SetText(NameOf(item) .. '  |cff999999' .. (item.helpful and 'buff' or 'debuff') .. ' on ' .. unit .. ', ' .. item.id .. roles .. '|r')
			row.box:SetText(ToBox(item.text))
			row.sound:SetText(SoundName(item.sound))
			local editing = list.editing == item
			row.box:SetShown(not editing)
			row.unit:SetShown(editing)
			row.type:SetShown(editing)
			row.unit:SetText(NameIn(UNITS, item.unit or 'player') or item.unit)
			row.type:SetText(NameIn(TYPES, item.helpful and true or false))
			row.edit:SetText(editing and 'Done' or 'Edit')
			row.frame:Show()
		else
			row.frame:Hide()
		end
	end
end

local function Row(list, index)
	local frame = CreateFrame('Frame', nil, list)
	frame:SetSize(list.width, ROW)
	frame:SetPoint('TOPLEFT', 0, -TOP - (index - 1) * ROW)
	local row = { frame = frame }
	row.icon = frame:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(32, 32)
	row.icon:SetPoint('TOPLEFT', 2, -4)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.name = O.Label(frame, '')
	row.name:SetPoint('TOPLEFT', 42, -4)
	row.name:SetWidth(list.width - 130)
	row.name:SetWordWrap(false)
	-- The game's tooltip of the aura, over its icon and over its name.
	local function Hover(width, height, x, y)
		local area = CreateFrame('Frame', nil, frame)
		area:SetSize(width, height)
		area:SetPoint('TOPLEFT', x, y)
		area:EnableMouse(true)
		area:SetScript('OnMouseUp', function(_, button)
			if button == 'RightButton' and row.item then
				row.edit:GetScript('OnClick')(row.edit)
			end
		end)
		area:SetScript('OnEnter', function(self)
			if row.item then
				O.Tooltip(self, row.item, 'Right-click: more options')
			end
		end)
		area:SetScript('OnLeave', function()
			GameTooltip:Hide()
		end)
		return area
	end
	row.iconArea = Hover(32, 32, 2, -4)
	row.nameArea = Hover(list.width - 150, 15, 42, -2)
	row.box = O.EditBox(frame, list.width - 176, function()
		Save(row.box)
	end)
	row.box:SetPoint('TOPLEFT', 48, -20)
	row.box:SetScript('OnEditFocusLost', Save)
	row.sound = O.DropButton(frame, 110, function(self)
		local item = row.item
		O.OpenDrop(self, SOUNDS, item.sound, function(sound)
			item.sound = sound
			if sound then
				PlaySound(sound, 'Master') -- (so you hear what you picked)
			end
			ns.Changed()
		end)
	end)
	row.sound:SetPoint('TOPRIGHT', -2, -19)
	row.remove = O.Button(frame, 'X', 24, function()
		row.box:ClearFocus()
		ns.Remove(list.group, row.item)
	end)
	row.remove:SetPoint('TOPRIGHT', -2, -1)
	row.remove:SetHeight(16) -- (low: clear of the sound list under it)
	row.edit = O.Button(frame, 'Edit', 46, function()
		row.box:ClearFocus() -- (typed words are saved first)
		list.editing = list.editing ~= row.item and row.item or nil
		Fill(list)
	end)
	row.edit:SetPoint('RIGHT', row.remove, 'LEFT', -4, 0)
	row.edit:SetHeight(16)
	row.edit:SetNormalFontObject('GameFontNormalSmall')
	row.edit:SetHighlightFontObject('GameFontHighlightSmall')
	row.unit = O.DropButton(frame, 112, function(self)
		local item = row.item
		O.OpenDrop(self, UNITS, item.unit or 'player', function(unit)
			Change(list, item, unit, item.helpful)
		end)
	end)
	row.unit:SetPoint('TOPLEFT', 42, -19)
	row.type = O.DropButton(frame, 90, function(self)
		local item = row.item
		O.OpenDrop(self, TYPES, item.helpful and true or false, function(helpful)
			Change(list, item, item.unit or 'player', helpful)
		end)
	end)
	row.type:SetPoint('LEFT', row.unit, 'RIGHT', 4, 0)
	return row
end

local function Create(panel)
	local list = CreateFrame('Frame', nil, panel)
	list.width = panel:GetWidth() - 12
	list:SetSize(list.width, HEIGHT)
	list.page, list.unit, list.helpful = 1, 'player', false
	list.instance = O.Check(list, 'Only in dungeons and raids', function(on)
		list.group.instanceOnly = on
		ns.Refresh()
	end)
	list.instance:SetPoint('TOPLEFT', 2, 0)
	list.textSize = O.Slider(list, 'Text size', 10, 32, 1, function(value)
		list.group.textSize = value ~= 16 and value or nil -- (the default is not saved)
		ns.Refresh()
	end)
	list.textSize:SetPoint('TOPLEFT', panel, 'TOPLEFT', 536, -48) -- (in line with the group's other sliders)

	local label = O.Label(list, 'Add spell ID:')
	label:SetPoint('TOPLEFT', 6, -32)
	list.idBox = O.EditBox(list, 64)
	list.idBox:SetPoint('TOPLEFT', 90, -28)
	list.unitButton = O.DropButton(list, 96, function(self)
		O.OpenDrop(self, UNITS, list.unit, function(unit)
			list.unit = unit
			self:SetText(NameIn(UNITS, unit))
		end)
	end)
	list.unitButton:SetText(NameIn(UNITS, list.unit))
	list.unitButton:SetPoint('TOPLEFT', 160, -28)
	list.typeButton = O.DropButton(list, 80, function(self)
		O.OpenDrop(self, TYPES, list.helpful, function(helpful)
			list.helpful = helpful
			self:SetText(NameIn(TYPES, helpful))
		end)
	end)
	list.typeButton:SetText(NameIn(TYPES, list.helpful))
	list.typeButton:SetPoint('LEFT', list.unitButton, 'RIGHT', 4, 0)
	local function Add()
		local id = tonumber(list.idBox:GetText())
		if not (id and GetSpellInfo(id)) then
			ns.Print('the game knows no spell with this ID.')
			return
		end
		local unit = list.unit
		list.idBox:SetText('')
		-- (at the top, so it is seen at once)
		list.search:SetText('')
		list.page = 1
		ns.Place(list.group, { kind = 'alert', id = id, unit = unit ~= 'player' and unit or nil, helpful = list.helpful or nil, byName = true }, 1)
	end
	list.idBox:SetScript('OnEnterPressed', function(self)
		self:ClearFocus()
		Add()
	end)
	list.addButton = O.Button(list, 'Add', 46, Add)
	list.addButton:SetPoint('LEFT', list.typeButton, 'RIGHT', 4, 0)

	local searching = O.Label(list, 'Search:')
	searching:SetPoint('TOPLEFT', 6, -58)
	list.search = O.EditBox(list, 150)
	list.search:SetPoint('TOPLEFT', 90, -54)
	list.search:SetScript('OnTextChanged', function()
		if list.group and list.rows then
			list.page = 1
			Fill(list)
		end
	end)
	local function Turn(by)
		list.page = list.page + by
		Fill(list)
	end
	list.back = O.Button(list, '<', 24, function()
		Turn(-1)
	end)
	list.back:SetPoint('TOPLEFT', list.width - 170, -54)
	list.pageText = O.Label(list, '')
	list.pageText:SetPoint('LEFT', list.back, 'RIGHT', 6, 0)
	list.forward = O.Button(list, '>', 24, function()
		Turn(1)
	end)
	list.forward:SetPoint('TOPRIGHT', -2, -54)

	list.rows = {}
	for i = 1, ROWS do
		list.rows[i] = Row(list, i)
	end
	return list
end

--- Shows the list of `group` in its panel, `top` px down (nil group: none). Returns the height it takes.
function O.AlertList(panel, group, top)
	local list = panel.alertList
	if not group then
		if list then
			list:Hide()
		end
		return 0
	end
	if not list then
		list = Create(panel)
		panel.alertList = list
	end
	if list.group ~= group then
		for _, row in ipairs(list.rows) do
			row.box:ClearFocus()
		end
		list.group, list.page, list.editing = group, 1, nil
		list.search:SetText('')
	end
	list:ClearAllPoints()
	list:SetPoint('TOPLEFT', panel, 'TOPLEFT', 6, -top)
	list.instance:SetChecked(group.instanceOnly ~= false)
	list.textSize:Load(group.textSize or 16)
	list:Show()
	Fill(list)
	return HEIGHT
end
