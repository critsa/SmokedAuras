--[[ The action button glow.

Our OWN copies of the game's glow frame (template ActionBarButtonSpellActivationAlert: its textures and animations). We do
not call the game's ActionButton_ShowOverlayGlow: its shared pool of frames, touched by an addon, can taint the real action
bars. For the same reason the template's "animOut" is never played (its end puts the frame into that pool): the glow is
simply stopped and hidden. --]]

local _, ns = ...

local Glow = {}
ns.Glow = Glow

local pool, count = {}, 0

local function New()
	count = count + 1
	local ok, frame = pcall(CreateFrame, 'Frame', 'SmokedAurasGlow' .. count, UIParent, 'ActionBarButtonSpellActivationAlert')
	if ok and frame and frame.animIn then
		return frame
	end
	-- (a client without the template: the game's gold button border, still; said once, so we know)
	if count == 1 then
		ns.Print('the game\'s glow animation is not available here: a still gold border is shown instead.')
	end
	frame = CreateFrame('Frame', nil, UIParent)
	local edge = frame:CreateTexture(nil, 'OVERLAY')
	edge:SetAllPoints()
	edge:SetTexture([[Interface\Buttons\UI-ActionButton-Border]])
	edge:SetTexCoord(0.18, 0.82, 0.18, 0.82)
	edge:SetBlendMode('ADD')
	edge:SetVertexColor(1, 0.82, 0.1)
	return frame
end

--- Switches the glow of an icon on or off. `size`: the icon's size.
function Glow.Set(icon, on, size)
	local glow = icon.glow
	if on then
		if glow and icon.glowSize == size then
			return
		end
		if not glow then
			glow = table.remove(pool) or New()
			icon.glow = glow
		end
		icon.glowSize = size
		glow:SetParent(icon)
		glow:SetFrameLevel(icon:GetFrameLevel() + 5)
		glow:ClearAllPoints()
		glow:SetSize(size * 1.4, size * 1.4)
		glow:SetPoint('TOPLEFT', icon, 'TOPLEFT', -size * 0.2, size * 0.2)
		glow:SetPoint('BOTTOMRIGHT', icon, 'BOTTOMRIGHT', size * 0.2, -size * 0.2)
		glow:Show()
		if glow.animIn then
			glow.animIn:Stop()
			glow.animIn:Play()
		end
	elseif glow then
		if glow.animIn then
			glow.animIn:Stop()
		end
		glow:Hide()
		icon.glow, icon.glowSize = nil, nil
		pool[#pool + 1] = glow
	end
end
