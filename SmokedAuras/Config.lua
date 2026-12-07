--[[ The numbers and the defaults of SmokedAuras. --]]

local _, ns = ...
_G.SmokedAuras = ns -- (the editor, SmokedAuras_Options, reaches the addon through this)

ns.GCD = 1.5          -- a cooldown no longer than this is the global cooldown: it never counts as "was on cooldown"
ns.PROC_MAX = 120     -- a buff of yours that lasts this long or less (seconds) is learned as a proc
ns.LEARN_MAX = 100    -- at most this many learned procs are kept
ns.GREEN = { 0.2, 1, 0.2 }   -- the time left of a buff
ns.RED = { 1, 0.25, 0.25 }   -- the time left of a cooldown
ns.YELLOW = { 1, 0.85, 0.1 } -- the time left of your debuff on the target

-- A new group (`x`, `y`: its centre, from the centre of the screen).
ns.GroupDefaults = {
	orientation = 'h', -- 'h' side by side, 'v' one under the other
	size = 36,         -- a slot, px
	scale = 1,
	gap = 4,           -- px between slots
	x = 0, y = 0,
}

-- What a new alert group starts with instead: bigger icons, above the middle of the screen.
ns.AlertDefaults = {
	size = 52,
	gap = 20,
	y = 220,
	instanceOnly = true, -- only in dungeons, raids and scenarios
}

-- The options of an icon in an ability group (saved only when changed).
ns.ItemDefaults = {
	greyCooldown = true, -- no colour while it is on cooldown (the global cooldown does not count)
	readyGlow = false, -- glow when it comes off cooldown
	readyTime = 1,     -- for this many seconds (0: until it is used)
	showBuff = true,   -- while the buff it gives is on you, show the buff and its time
	buffGlow = false,  -- glow while that buff is up (in a buff group: while the icon shows)
	trackDebuff = false, -- show the time left of the debuff it puts on your target (yours only)
}

function ns.Option(item, key)
	local value = item[key]
	if value == nil then
		return ns.ItemDefaults[key]
	end
	return value
end
