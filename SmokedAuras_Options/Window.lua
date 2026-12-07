--[[ The editor window, its small building blocks, and dragging an icon. --]]

local ns = SmokedAuras

local O = {}
ns.Options = O

local WIDTH, HEIGHT = 1050, 560
local LINE = { 0.35, 0.35, 0.4, 0.9 }

--- A flat dark box with a thin outline.
function O.Box(frame, alpha)
	local edge = frame:CreateTexture(nil, 'BACKGROUND', nil, -2)
	edge:SetPoint('TOPLEFT', -1, 1)
	edge:SetPoint('BOTTOMRIGHT', 1, -1)
	edge:SetColorTexture(LINE[1], LINE[2], LINE[3], LINE[4])
	local back = frame:CreateTexture(nil, 'BACKGROUND', nil, -1)
	back:SetAllPoints()
	back:SetColorTexture(0.04, 0.04, 0.06, alpha or 0.97)
	return frame
end

--- Makes a menu close with a click anywhere outside of it (an unseen button over the whole screen, just under the menu).
-- Clicks inside the menu leave it open.
function O.CloseOutside(menu)
	local catcher = CreateFrame('Button', nil, menu:GetParent())
	catcher:SetFrameStrata('DIALOG')
	catcher:SetFrameLevel(1)
	catcher:SetAllPoints(UIParent)
	catcher:RegisterForClicks('AnyUp')
	catcher:Hide()
	catcher:SetScript('OnClick', function()
		menu:Hide()
	end)
	menu:SetFrameStrata('DIALOG')
	menu:SetFrameLevel(20)
	menu:EnableMouse(true)
	menu:SetScript('OnShow', function()
		catcher:Show()
	end)
	menu:SetScript('OnHide', function()
		catcher:Hide()
	end)
	menu.catcher = catcher
end

function O.Label(parent, text, font)
	local label = parent:CreateFontString(nil, 'ARTWORK', font or 'GameFontHighlightSmall')
	label:SetJustifyH('LEFT')
	label:SetText(text or '')
	return label
end

function O.Button(parent, text, width, onClick)
	local button = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
	button:SetSize(width, 20)
	button:SetText(text)
	button:SetScript('OnClick', onClick)
	return button
end

function O.Check(parent, text, onClick)
	local check = CreateFrame('CheckButton', nil, parent, 'UICheckButtonTemplate')
	check:SetSize(22, 22)
	check.text = O.Label(check, text)
	check.text:SetPoint('LEFT', check, 'RIGHT', 2, 0)
	check:SetScript('OnClick', function(self)
		onClick(self:GetChecked() and true or false)
	end)
	return check
end

local boxes = 0
function O.EditBox(parent, width, onEnter)
	boxes = boxes + 1
	local box = CreateFrame('EditBox', 'SmokedAurasEdit' .. boxes, parent, 'InputBoxTemplate')
	box:SetSize(width, 18)
	box:SetAutoFocus(false)
	box:SetScript('OnEnterPressed', function(self)
		self:ClearFocus()
		if onEnter then
			onEnter(self:GetText())
		end
	end)
	box:SetScript('OnEscapePressed', function(self)
		self:ClearFocus()
	end)
	return box
end

local sliders = 0
--- A slider with its title and value; `set` is called as it moves.
function O.Slider(parent, title, min, max, step, set)
	sliders = sliders + 1
	local name = 'SmokedAurasSlider' .. sliders
	local slider = CreateFrame('Slider', name, parent, 'OptionsSliderTemplate')
	slider:SetSize(120, 14)
	slider:SetMinMaxValues(min, max)
	slider:SetValueStep(step)
	if slider.SetObeyStepOnDrag then
		slider:SetObeyStepOnDrag(true)
	end
	for _, suffix in ipairs({ 'Low', 'High' }) do
		local text = _G[name .. suffix]
		if text then
			text:SetText('')
		end
	end
	local label = _G[name .. 'Text'] or O.Label(slider)
	local function Show(value)
		local shown = step < 1 and string.format('%.2f', value) or tostring(value)
		label:SetText(title .. ': ' .. shown)
	end
	slider:SetScript('OnValueChanged', function(_, value)
		value = math.floor(value / step + 0.5) * step
		Show(value)
		if not slider.loading and value ~= slider.value then
			slider.value = value
			set(value)
		end
	end)
	function slider:Load(value)
		self.loading = true
		self.value = value
		self:SetValue(value)
		Show(value)
		self.loading = nil
	end
	return slider
end

--- A scrolling area; returns the scroll frame and the frame to fill (set its height).
local scrolls = 0
function O.Scroll(parent, width, height)
	scrolls = scrolls + 1
	local scroll = CreateFrame('ScrollFrame', 'SmokedAurasScroll' .. scrolls, parent, 'UIPanelScrollFrameTemplate')
	scroll:SetSize(width, height)
	local child = CreateFrame('Frame', nil, scroll)
	child:SetSize(width, height)
	scroll:SetScrollChild(child)
	return scroll, child
end

--- The game's tooltip of an icon (a palette entry or a group's item).
function O.Tooltip(owner, entry, hint)
	GameTooltip:SetOwner(owner, 'ANCHOR_RIGHT')
	if entry.kind == 'item' then
		GameTooltip:SetItemByID(entry.id)
	elseif entry.kind == 'trinket' then
		if not (GetInventoryItemID('player', entry.slot) and GameTooltip:SetInventoryItem('player', entry.slot)) then
			GameTooltip:SetText('Trinket ' .. (entry.slot - 12))
		end
	else
		local id = entry.kind == 'spell' and ns.Current(entry.id) or entry.id
		GameTooltip:SetSpellByID(id)
		GameTooltip:AddLine('Spell ID ' .. id, 0.6, 0.6, 0.6)
	end
	if hint then
		GameTooltip:AddLine(hint, 0.5, 0.8, 1)
	end
	GameTooltip:Show()
end

--- The picture of a spell itself, whatever your talents put in its place (from OwnIcons.lua, for every specialisation).
function O.OwnTexture(id)
	return O.OwnIcons and O.OwnIcons[id] or GetSpellTexture(id)
end

--- The picture of an entry.
function O.Texture(entry)
	if entry.kind == 'item' then
		return GetItemIcon(entry.id)
	elseif entry.kind == 'trinket' then
		return GetInventoryItemTexture('player', entry.slot) or [[Interface\PaperDoll\UI-PaperDoll-Slot-Trinket]]
	end
	local id = entry.kind == 'spell' and ns.Current(entry.id) or entry.id
	local texture = GetSpellTexture(id)
	if texture == 134400 then -- (the question mark: a talent you have not picked, answered with its row's stand-in)
		return O.OwnTexture(id)
	end
	return texture
end

-- Dragging an icon: a copy of its picture follows the mouse; where it is let go decides (Editor.lua: O.Dropped).
local ghost
function O.StartDrag(entry, from)
	if not ghost then
		ghost = CreateFrame('Frame', nil, UIParent)
		ghost:SetFrameStrata('TOOLTIP')
		ghost:SetSize(32, 32)
		ghost.texture = ghost:CreateTexture(nil, 'OVERLAY')
		ghost.texture:SetAllPoints()
		ghost:SetScript('OnUpdate', function(self)
			local x, y = GetCursorPosition()
			local scale = UIParent:GetEffectiveScale()
			self:ClearAllPoints()
			self:SetPoint('CENTER', UIParent, 'BOTTOMLEFT', x / scale, y / scale)
		end)
	end
	O.dragging = { entry = entry, from = from }
	ghost.texture:SetTexture(O.Texture(entry))
	ghost:Show()
	GameTooltip:Hide()
end

function O.StopDrag()
	local drag = O.dragging
	O.dragging = nil
	if ghost then
		ghost:Hide()
	end
	if drag then
		O.Dropped(drag.entry, drag.from)
	end
end

-- The window ----------------------------------------------------------------------------------------------------------

local window = CreateFrame('Frame', 'SmokedAurasWindow', UIParent)
window:Hide()
window:SetSize(WIDTH, HEIGHT)
window:SetPoint('CENTER', UIParent, 'CENTER', 0, 40)
window:SetFrameStrata('HIGH')
window:SetToplevel(true)
window:SetMovable(true)
window:SetClampedToScreen(true)
window:EnableMouse(true)
window:RegisterForDrag('LeftButton')
window:SetScript('OnDragStart', window.StartMoving)
window:SetScript('OnDragStop', window.StopMovingOrSizing)
O.Box(window)
O.window = window

window.title = O.Label(window, 'SmokedAuras', 'GameFontNormalLarge')
window.title:SetPoint('TOPLEFT', 14, -12)
window.joke = O.Label(window, '(because Apaki is always Smoked)', 'GameFontDisableSmall')
window.joke:SetPoint('BOTTOMLEFT', window.title, 'BOTTOMRIGHT', 6, 1)
window.hint = O.Label(window, 'Drag icons into a group. Drag the blue boxes on screen to place them. Right-click: options of an icon, or position of a box.',
	'GameFontDisableSmall')
window.hint:SetPoint('BOTTOMLEFT', 14, 10)
window.close = CreateFrame('Button', nil, window, 'UIPanelCloseButton')
window.close:SetPoint('TOPRIGHT', 0, 0)

-- The corner at the bottom right: drag it to make the window as tall as you like (kept for next time).
window:SetResizable(true)
window:SetMinResize(WIDTH, HEIGHT)
window:SetMaxResize(WIDTH, 2000)
local grip = CreateFrame('Button', nil, window)
grip:SetSize(16, 16)
grip:SetPoint('BOTTOMRIGHT', -2, 2)
grip:SetNormalTexture([[Interface\ChatFrame\UI-ChatIM-SizeGrabber-Up]])
grip:SetHighlightTexture([[Interface\ChatFrame\UI-ChatIM-SizeGrabber-Highlight]])
grip:SetPushedTexture([[Interface\ChatFrame\UI-ChatIM-SizeGrabber-Down]])
grip:SetScript('OnMouseDown', function()
	window:StartSizing('BOTTOM')
end)
grip:SetScript('OnMouseUp', function()
	window:StopMovingOrSizing()
	window:SetUserPlaced(false) -- (the game keeps nothing of its own)
	ns.account.windowHeight = math.floor(window:GetHeight() + 0.5)
end)
O.grip = grip

window:SetScript('OnShow', function()
	ns.SetEditing(true)
	ns.GroupList() -- (the saved settings are read)
	-- (not taller than the screen, which may be another one by now)
	local height = math.min(ns.account.windowHeight or HEIGHT, UIParent:GetHeight() or HEIGHT)
	window:SetHeight(math.max(HEIGHT, height))
	O.Refresh()
end)
window:SetScript('OnHide', function()
	if O.ClosePopups then
		O.ClosePopups()
	end
	ns.SetEditing(false)
end)
tinsert(UISpecialFrames, 'SmokedAurasWindow') -- (Escape closes it)

function O.Toggle()
	window:SetShown(not window:IsShown())
end

--- Draws the lists again (after a change).
function O.Refresh()
	if window:IsShown() then
		O.RefreshPalette()
		O.RefreshGroups()
	end
end

ns.OnChanged = O.Refresh
ns.OnBuffFound = O.Refresh -- (an ability's buff was seen for the first time: it joins the list under its group)
ns.OnLearned = function()
	if window:IsShown() then
		O.RefreshPalette()
	end
end
