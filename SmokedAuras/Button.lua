--[[ The minimap button: left click opens the editor (/sa). Drag it round the map to move it; "/sa button" hides or shows
it. Its angle and that choice are the account's. A minimap button collector (ApakUI's, for one) may take it. --]]

local _, ns = ...

local ICON = [[Interface\AddOns\SmokedAuras\Media\Logo]]
local ANGLE = 195 -- degrees, until it is dragged

local button

local function Place()
	if button:GetParent() ~= Minimap then
		return -- (a collector has it)
	end
	local angle = math.rad(ns.account.buttonAngle or ANGLE)
	local radius = (Minimap:GetWidth() or 140) / 2 + 5
	button:ClearAllPoints()
	button:SetPoint('CENTER', Minimap, 'CENTER', math.cos(angle) * radius, math.sin(angle) * radius)
end

-- While it is dragged: it follows the cursor round the map.
local function Follow()
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	local cx, cy = Minimap:GetCenter()
	if cx and x then
		ns.account.buttonAngle = math.floor(math.deg(math.atan2(y / scale - cy, x / scale - cx)) + 0.5)
		Place()
	end
end

local function Build()
	button = CreateFrame('Button', 'SmokedAuras_MinimapButton', Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata('MEDIUM')
	button:SetFrameLevel(Minimap:GetFrameLevel() + 6)
	button.icon = button:CreateTexture(nil, 'ARTWORK')
	button.icon:SetTexture(ICON)
	button.icon:SetSize(22, 22)
	button.icon:SetPoint('CENTER')
	button.light = button:CreateTexture(nil, 'HIGHLIGHT')
	button.light:SetTexture([[Interface\Minimap\UI-Minimap-ZoomButton-Highlight]])
	button.light:SetBlendMode('ADD')
	button.light:SetAllPoints()
	button:RegisterForClicks('LeftButtonUp')
	button:RegisterForDrag('LeftButton')
	button:SetScript('OnClick', function()
		SlashCmdList.SMOKEDAURAS('')
	end)
	button:SetScript('OnDragStart', function(self)
		if self:GetParent() == Minimap then
			self:SetScript('OnUpdate', Follow)
		end
	end)
	button:SetScript('OnDragStop', function(self)
		self:SetScript('OnUpdate', nil)
	end)
	button:SetScript('OnEnter', function(self)
		GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
		GameTooltip:AddLine('SmokedAuras')
		GameTooltip:AddLine('Left click: open the editor (/sa)', 1, 1, 1)
		GameTooltip:AddLine('Drag: move the button. /sa button: hide it', 1, 1, 1)
		GameTooltip:Show()
	end)
	button:SetScript('OnLeave', function()
		GameTooltip:Hide()
	end)
end

--- Shows or hides the button as saved.
function ns.ApplyButton()
	if not Minimap then
		return
	end
	ns.Load()
	if ns.account.hideButton then
		if button then
			button:Hide()
		end
		return
	end
	if not button then
		Build()
	end
	button:Show()
	Place()
end

local loader = CreateFrame('Frame')
loader:RegisterEvent('PLAYER_LOGIN')
loader:SetScript('OnEvent', ns.ApplyButton)
