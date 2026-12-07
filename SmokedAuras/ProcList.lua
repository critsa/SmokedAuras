--[[ A starter list of proc buffs, by specialisation id: the ids of the BUFF on you (7.3.5).

Written from memory, not complete and not checked against the game: an id the game does not know is not shown, and what is
missing is learned while you play (or added by its id in the editor). --]]

local _, ns = ...

-- A starter list of abilities that put a buff on you: ability spell id -> buff spell id. Also from memory and not complete:
-- the buff of an ability is learned the first time you get it.
ns.AbilityBuffs = {}
for _, id in ipairs({
	-- (the buff has the ability's own id)
	31884, 642, 498, 31821, 105809, 31850, 1022, 1044, -- Paladin
	1719, 871, 12975, 118038, 184364, 107574, -- Warrior
	19574, 186265, 5384, 186257, 193530, 193526, -- Hunter
	13750, 31224, 5277, 2983, 1966, 121471, -- Rogue
	47585, 33206, 47536, 10060, 586, -- Priest
	48792, 48707, 55233, 51271, 49028, -- Death Knight
	108271, 114050, 114051, 114052, 2825, 32182, 58875, -- Shaman
	12472, 190319, 12042, 45438, 80353, 235313, 11426, -- Mage
	104773, 108416, -- Warlock
	115203, 122783, 122278, 137639, 152173, -- Monk
	22812, 61336, 106951, 5217, 102560, 102543, 102558, 1850, 194223, -- Druid
	198589, 196555, 187827, -- Demon Hunter
}) do
	ns.AbilityBuffs[id] = id
end
-- (the buff has another id)
ns.AbilityBuffs[53600] = 132403  -- Shield of the Righteous
ns.AbilityBuffs[2565] = 132404   -- Shield Block
ns.AbilityBuffs[190784] = 221883 -- Divine Steed

ns.ProcList = {
	-- Mage: Arcane, Fire, Frost
	[62] = { 79683 }, [63] = { 48108, 48107 }, [64] = { 44544, 190446 },
	-- Paladin: Holy, Protection, Retribution
	[65] = { 54149, 223819 }, [66] = { 85416, 223819 }, [70] = { 223819, 209785 },
	-- Warrior: Arms, Fury, Protection
	[71] = {}, [72] = { 184362, 85739 }, [73] = { 5302 },
	-- Druid: Balance, Feral, Guardian, Restoration
	[102] = { 164545, 164547 }, [103] = { 135700, 69369 }, [104] = { 213708, 93622 }, [105] = { 16870 },
	-- Death Knight: Blood, Frost, Unholy
	[250] = { 81141 }, [251] = { 51124, 59052 }, [252] = { 81340 },
	-- Hunter: Beast Mastery, Marksmanship, Survival
	[253] = {}, [254] = { 194594, 223138 }, [255] = {},
	-- Priest: Discipline, Holy, Shadow
	[256] = { 114255 }, [257] = { 114255 }, [258] = { 124430 },
	-- Rogue: Assassination, Outlaw, Subtlety
	[259] = {}, [260] = { 195627 }, [261] = {},
	-- Shaman: Elemental, Enhancement, Restoration
	[262] = { 77762 }, [263] = { 201846, 215785 }, [264] = { 53390, 77762 },
	-- Warlock: Affliction, Demonology, Destruction
	[265] = {}, [266] = { 205146 }, [267] = { 117828 },
	-- Monk: Brewmaster, Windwalker, Mistweaver
	[268] = {}, [269] = { 116768 }, [270] = { 202090, 197206 },
	-- Demon Hunter: Havoc, Vengeance
	[577] = {}, [581] = {},
}
