--[[ The groups on screen: one frame each, placed by its centre, its icons side by side or one under the other.

While the editor is open every group shows as a labelled box that can be dragged. Otherwise the frames take no mouse. --]]

local _, ns = ...

local Groups = { frames = {} }
ns.Groups = Groups

local function Place(frame)
	local group = frame.group
	local scale = group.scale > 0 and group.scale or 1
	frame:SetScale(scale)
	frame:ClearAllPoints()
	frame:SetPoint('CENTER', UIParent, 'CENTER', group.x / scale, group.y / scale)
end

-- After a drag: where the centre is now, from the centre of the screen (in screen px, whatever the scale).
local function Drop(frame)
	frame:StopMovingOrSizing()
	local x, y = frame:GetCenter()
	local group = frame.group
	if x and y and group then
		local scale = frame:GetScale()
		group.x = math.floor(x * scale - UIParent:GetWidth() / 2 + 0.5)
		group.y = math.floor(y * scale - UIParent:GetHeight() / 2 + 0.5)
		Place(frame)
	end
end
Groups.Drop = Drop

local function Frame(index)
	local frame = Groups.frames[index]
	if not frame then
		frame = CreateFrame('Frame', 'SmokedAurasGroup' .. index, UIParent)
		frame:SetFrameStrata('MEDIUM')
		frame:SetMovable(true)
		frame:SetClampedToScreen(true)
		frame:RegisterForDrag('LeftButton')
		frame:SetScript('OnDragStart', function(self)
			if ns.editing then
				self:StartMoving()
			end
		end)
		frame:SetScript('OnDragStop', Drop)
		frame:SetScript('OnMouseUp', function(self, mouse)
			if mouse == 'RightButton' and ns.editing and ns.OnPlaceMenu then
				ns.OnPlaceMenu(self.group) -- (Editor.lua)
			end
		end)
		frame.back = frame:CreateTexture(nil, 'BACKGROUND')
		frame.back:SetPoint('TOPLEFT', -4, 4)
		frame.back:SetPoint('BOTTOMRIGHT', 4, -4)
		frame.back:SetColorTexture(0.2, 0.5, 0.9, 0.35)
		frame.label = frame:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
		frame.label:SetPoint('BOTTOM', frame, 'TOP', 0, 6)
		frame.icons = {}
		Groups.frames[index] = frame
	end
	return frame
end

--- Puts the icons that show next to each other, and sizes the frame around them.
function Groups.Arrange(frame)
	local group = frame.group
	local size, gap = group.size, group.gap
	local n = 0
	for _, icon in ipairs(frame.icons) do
		if icon.item and icon.visible then
			n = n + 1
		end
	end
	local length = math.max(1, n) * (size + gap) - gap
	local vertical = group.orientation == 'v'
	frame:SetSize(vertical and size or length, vertical and length or size)
	local at = 0
	for _, icon in ipairs(frame.icons) do
		if icon.item and icon.visible then
			icon:ClearAllPoints()
			icon:SetPoint('TOPLEFT', frame, 'TOPLEFT', vertical and 0 or at * (size + gap), vertical and -at * (size + gap) or 0)
			icon:Show()
			at = at + 1
		else
			icon:Hide()
		end
	end
end

--- Shows or hides an icon of a group; true if that changed (the group is then arranged again).
function Groups.SetVisible(icon, visible)
	visible = visible and true or false
	if icon.visible == visible then
		return false
	end
	icon.visible = visible
	return true
end

--- Makes the frames and the icons of the current specialisation's groups.
function Groups.Build()
	local list = ns.GroupList()
	for index, group in ipairs(list) do
		local frame = Frame(index)
		frame.group = group
		-- (an alert group makes icons only for what is active: Alerts.lua)
		local items = group.kind == 'alert' and 0 or #group.items
		local doubles = group.kind == 'ability' and ns.Abilities.Doubles(group.items)
		for i = 1, items do
			local item = group.items[i]
			local icon = frame.icons[i]
			if not icon then
				icon = ns.Icon.New(frame)
				frame.icons[i] = icon
			end
			if icon.item ~= item then
				ns.Icon.Release(icon)
			end
			icon.item, icon.group = item, group
			ns.Icon.SetSize(icon, group.size)
			-- (an ability shows if you have it; a buff only while it is on you; in the editor a buff shows dimmed)
			local visible
			if group.kind == 'buff' then
				visible = ns.editing or icon.visible
			else
				visible = ns.Abilities.Has(item) and not (doubles and doubles[item])
			end
			icon.visible = visible and true or false
		end
		for i = items + 1, #frame.icons do
			ns.Icon.Release(frame.icons[i])
			frame.icons[i].visible = false
		end
		frame:EnableMouse(ns.editing and true or false)
		frame.back:SetShown(ns.editing and true or false)
		frame.label:SetShown(ns.editing and true or false)
		frame.label:SetText(group.name)
		Place(frame)
		if group.kind ~= 'alert' then
			Groups.Arrange(frame)
		end
		frame:Show()
	end
	for index = #list + 1, #Groups.frames do
		local frame = Groups.frames[index]
		frame.group = nil
		for _, icon in ipairs(frame.icons) do
			ns.Icon.Release(icon)
		end
		frame:Hide()
	end
	ns.Alerts.Build()
end

--- Calls `fn(icon, frame)` for every icon of the groups of a kind.
function Groups.Each(kind, fn)
	for _, frame in ipairs(Groups.frames) do
		if frame.group and frame.group.kind == kind then
			for _, icon in ipairs(frame.icons) do
				if icon.item then
					fn(icon, frame)
				end
			end
		end
	end
end
