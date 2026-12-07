--[[ One icon on screen: a plain square picture (no border), the game's cooldown swipe, a count, the time left (green: a
buff, red: a cooldown) and the glow. It only displays (it takes no clicks), so it may change at any time, in combat too.

The times are counted by ONE script, ten times a second, which runs only while there is a time on screen. --]]

local _, ns = ...

local Icon = {}
ns.Icon = Icon

local timed = {} -- icon -> true: its time runs
local ticker = CreateFrame('Frame')
ticker:Hide()
ns.ticker = ticker

--- "2h", "3m", "45": whole numbers only.
function ns.TimeText(left)
	if left >= 3600 then
		return math.ceil(left / 3600) .. 'h'
	elseif left >= 60 then
		return math.ceil(left / 60) .. 'm'
	end
	return string.format('%d', math.max(0, math.ceil(left)))
end

local age = 0
ticker:SetScript('OnUpdate', function(self, elapsed)
	age = age + elapsed
	if age < 0.1 then
		return
	end
	age = 0
	local now = GetTime()
	for icon in pairs(timed) do
		local text = ns.TimeText(icon.expires - now)
		if icon.shownText ~= text then
			icon.shownText = text
			icon.time:SetText(text)
		end
		if icon.expires <= now then
			timed[icon] = nil
			-- (it ended: look again, in case the event is late)
			ns.Mark(icon.kind == 'cooldown' and 'state' or icon.kind == 'debuff' and 'target' or 'auras')
		end
	end
	if not next(timed) then
		self:Hide()
	end
end)

function Icon.New(parent)
	local icon = CreateFrame('Frame', nil, parent)
	icon.texture = icon:CreateTexture(nil, 'ARTWORK')
	icon.texture:SetAllPoints()
	icon.texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	icon.cooldown = CreateFrame('Cooldown', nil, icon, 'CooldownFrameTemplate')
	icon.cooldown:SetAllPoints()
	-- (the numbers are above the swipe)
	icon.over = CreateFrame('Frame', nil, icon)
	icon.over:SetAllPoints()
	icon.over:SetFrameLevel(icon:GetFrameLevel() + 2)
	icon.count = icon.over:CreateFontString(nil, 'OVERLAY', 'NumberFontNormal')
	icon.count:SetPoint('BOTTOMRIGHT', -2, 2)
	icon.time = icon.over:CreateFontString(nil, 'OVERLAY', 'NumberFontNormalLarge')
	icon.time:SetPoint('CENTER', 0, 0)
	icon.time:SetTextColor(ns.GREEN[1], ns.GREEN[2], ns.GREEN[3])
	icon.glows = {} -- why it glows: 'proc', 'ready', 'buff'
	return icon
end

function Icon.SetSize(icon, size)
	if icon.size == size then
		return
	end
	icon.size = size
	icon:SetSize(size, size)
	if icon.glow then
		ns.Glow.Set(icon, true, size)
	end
end

function Icon.SetTexture(icon, file)
	if icon.file ~= file then
		icon.file = file
		icon.texture:SetTexture(file)
	end
end

--- Usable (white), out of resource (blue), unusable (grey); `grey`: no colour at all (none left).
function Icon.SetTint(icon, r, g, b, grey)
	icon.texture:SetVertexColor(r, g, b)
	icon.texture:SetDesaturated(grey and true or false)
end

function Icon.SetCooldown(icon, start, duration, enable)
	start, duration = start or 0, duration or 0
	if enable == 0 then
		start, duration = 0, 0
	end
	if icon.start == start and icon.duration == duration then
		return -- (setting it again would restart the swipe's flash)
	end
	icon.start, icon.duration = start, duration
	if start > 0 and duration > 0 then
		icon.cooldown:SetCooldown(start, duration)
		icon.cooldown:Show()
	else
		icon.cooldown:Hide()
	end
end

function Icon.SetCount(icon, count)
	icon.count:SetText(count and count ~= '' and count or '')
end

local COLOURS = { buff = ns.GREEN, cooldown = ns.RED, debuff = ns.YELLOW }

--- The time left until `expires` (nil or 0: none): green for a buff, red for a cooldown (`what` = true), yellow for your
-- debuff on the target (`what` = 'debuff'). While it is red or yellow, the numbers of the game (and of OmniCC) on the
-- swipe are off, so that there are never two. Call it before SetCooldown.
function Icon.SetTime(icon, expires, what)
	local kind = what == 'debuff' and 'debuff' or what and 'cooldown' or 'buff'
	if not expires or expires <= 0 or (kind ~= 'buff' and expires <= GetTime()) then
		expires, kind = nil, 'buff'
	end
	if (icon.kind or 'buff') ~= kind then
		icon.kind = kind
		icon.cooling = kind == 'cooldown'
		local colour = COLOURS[kind]
		icon.time:SetTextColor(colour[1], colour[2], colour[3])
		local own = kind ~= 'buff'
		icon.cooldown.noCooldownCount = own or nil
		if icon.cooldown.SetHideCountdownNumbers then
			icon.cooldown:SetHideCountdownNumbers(own)
		end
		icon.start = nil -- (the swipe is set again, so the other numbers come or go at once)
		if expires and icon.expires == expires then
			return
		end
	elseif icon.expires == expires then
		return
	end
	if expires then
		icon.expires = expires
		timed[icon] = true
		icon.shownText = ns.TimeText(expires - GetTime())
		icon.time:SetText(icon.shownText)
		ticker:Show()
	else
		icon.expires, icon.shownText = nil, nil
		timed[icon] = nil
		icon.time:SetText('')
	end
end

--- One reason to glow, on or off: the icon glows while there is any.
function Icon.Glow(icon, reason, on)
	icon.glows[reason] = on and true or nil
	ns.Glow.Set(icon, next(icon.glows) ~= nil, icon.size or 36)
end

--- An icon that is no longer used: nothing of it keeps running.
function Icon.Release(icon)
	Icon.SetTime(icon, nil)
	for reason in pairs(icon.glows) do
		icon.glows[reason] = nil
	end
	ns.Glow.Set(icon, false)
	icon.item, icon.group, icon.start, icon.duration = nil, nil, nil, nil
	icon.cooldown:Hide()
	icon:Hide()
end
