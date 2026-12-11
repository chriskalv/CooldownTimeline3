-- Stub world for the seal flow simulation (tests/seal_flow.test.mjs): game time, the player's
-- spellbook, the GCD, seal auras, hidden ("secret") values in combat as on WoW: Forever, the
-- holding and lane frames, and a CDTL3 table with the settings of the owner's setup. The real
-- addon code (cast handler, aura handler, cooldown poll, combat timers) runs on top of it.
NOW = 100
function GetTime() return NOW end

-- Secret values: reading one is allowed, any comparison or arithmetic throws (12.x rules).
local secretMT = {}
local function boom() error("attempt to use a secret value") end
for _, k in ipairs({ "__lt", "__le", "__add", "__sub", "__mul", "__div", "__concat", "__unm" }) do secretMT[k] = boom end
function Secret(v) return setmetatable({ hidden = v }, secretMT) end
function issecretvalue(v) return type(v) == "table" and getmetatable(v) == secretMT end

SECRET_CD, SECRET_AURAS, IN_COMBAT = false, false, false
function InCombatLockdown() return IN_COMBAT end
function UnitAffectingCombat() return IN_COMBAT end
function UnitExists(u) return u == "player" end
function UnitIsUnit(a, b) return a == b end
function UnitIsFriend() return true end
UIParent = { IsShown = function() return true end }
GameTooltip = { IsOwned = function() return false end, Hide = function() end }

-- spells: names from the client, the spellbook, real cooldowns, the GCD
SPELLS = {
	[20375] = "Seal of Command", [20154] = "Seal of Righteousness", [20305] = "Seal of the Crusader",
	[20165] = "Seal of Light", [20166] = "Seal of Wisdom", [20164] = "Seal of Justice",
	[20424] = "Seal of Command",	-- the proc: same name, its own spell ID, not in the spellbook
	[20271] = "Judgement",
	-- higher ranks (3.3.2's FollowRank), same names, IDs from Wowhead Forever: Seal of Command
	-- (rank of level 30), Seal of Righteousness (rank of level 10), Hammer of Justice (1 min cooldown)
	[20915] = "Seal of Command", [20287] = "Seal of Righteousness",
	[853] = "Hammer of Justice", [5588] = "Hammer of Justice",
	-- a Fury Warrior (3.3.1's Gore Drinker): the buff, its talent and the casts that give it
	[1323969] = "Gore Drinker", [1323967] = "Gore Drinker",
	[23881] = "Bloodthirst", [2687] = "Bloodrage", [18499] = "Berserker Rage", [12292] = "Death Wish",
	[90001] = "Reckless Swings",	-- a stub ID: StartBuffFromCast goes by the cast's name only
}
KNOWN = { [20375] = true, [20154] = true, [20271] = true }
-- spells the client reports only as overriding a known spell (IsSpellKnownOrOverridesKnown, not
-- IsSpellKnown)
OVERRIDES = {}
-- talents the character has (IsPlayerSpell knows talents and spells, as in the game)
TALENTS = {}
function IsPlayerSpell(id) return (TALENTS[id] or KNOWN[id]) and true or false end
COOLDOWNS = {}		-- id -> { start, dur } for spells with a cooldown of their own
GCD_START, GCD_END = -100, -100

local function hide(v) if SECRET_CD then return Secret(v) end return v end
C_Spell = {
	GetSpellName = function(id) return SPELLS[id] end,
	-- isActive / isOnGCD are never hidden; startTime / duration are hidden in combat
	GetSpellCooldown = function(id)
		local cd = COOLDOWNS[id]
		if cd and NOW < cd.start + cd.dur then
			return { isEnabled = true, isActive = true, isOnGCD = false, startTime = hide(cd.start), duration = hide(cd.dur) }
		end
		if KNOWN[id] and NOW < GCD_END then
			return { isEnabled = true, isActive = true, isOnGCD = true, startTime = hide(GCD_START), duration = hide(1.5) }
		end
		return { isEnabled = true, isActive = false, isOnGCD = false, startTime = hide(0), duration = hide(0) }
	end,
	GetSpellCooldownDuration = function() return { durationObject = true } end,
	GetSpellCharges = function() return nil end,
	GetSpellChargeDuration = function() return nil end,
}
C_Secrets = {
	ShouldSpellCooldownBeSecret = function() return SECRET_CD end,
	ShouldCooldownsBeSecret = function() return SECRET_CD end,
	ShouldAurasBeSecret = function() return SECRET_AURAS end,
}
C_CurveUtil, C_DurationUtil = {}, {}
function GetSpellBaseCooldown(id)
	if id == 20271 then return 10000, 1500 end
	if id == 853 or id == 5588 then return 60000, 1500 end
	return 0, 1500
end

-- the spellbook (C_SpellBook, one skill line): the spell IDs in SPELLBOOK's order, for the
-- release's CDTL3:ScanCurrentCooldowns
SPELLBOOK = {}
Enum = { SpellBookSpellBank = { Player = 0, Pet = 1 } }
C_SpellBook = {
	GetNumSpellBookSkillLines = function() return 1 end,
	GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #SPELLBOOK } end,
	GetSpellBookItemName = function(j) return SPELLS[SPELLBOOK[j]] end,
	GetSpellBookItemType = function(j) return 1, SPELLBOOK[j] end,
}

-- player auras; the index accessor errors while auras are secret, an aura handed out then has
-- secret fields
AURAS, NEXT_AURA = {}, 1
local function secretAura(a)
	local s = {}
	for k, v in pairs(a) do s[k] = (type(v) == "number" or k == "name") and Secret(v) or v end
	return s
end
C_UnitAuras = {
	GetAuraDataByIndex = function(unit, i, filter)
		if SECRET_AURAS then error("aura data is secret") end
		if unit ~= "player" or filter ~= "HELPFUL" then return nil end
		return AURAS[i]
	end,
	GetAuraDataByAuraInstanceID = function(unit, id)
		for _, a in ipairs(AURAS) do
			if a.auraInstanceID == id then return SECRET_AURAS and secretAura(a) or a end
		end
	end,
}
function HandOut(a) return SECRET_AURAS and secretAura(a) or a end

-- frames: lanes, bar frames and ready frames are shown, the holding areas are hidden
local function holder(name, shown)
	return { name = name, shown = shown, GetName = function(self) return self.name end,
		IsShown = function(self) return self.shown end }
end
CDTL3_Lane_1 = holder("CDTL3_Lane_1", true)
CDTL3_BarFrame_1_MF = holder("CDTL3_BarFrame_1_MF", true)
CDTL3_Ready_1_MF = holder("CDTL3_Ready_1_MF", true)
CDTL3_Active_Icon_Holding = holder("CDTL3_Active_Icon_Holding", false)
CDTL3_Bar_Holding = holder("CDTL3_Bar_Holding", false)
CDTL3_Offensive_Icon_Holding = holder("CDTL3_Offensive_Icon_Holding", false)
CDTL3_Offensive_Bar_Holding = holder("CDTL3_Offensive_Bar_Holding", false)

local function region()
	local r = { parent = CDTL3_Active_Icon_Holding }
	function r:SetParent(p) self.parent = p end
	function r:GetParent() return self.parent end
	function r:IsVisible() return self.parent ~= nil and self.parent.shown end
	function r:ClearAllPoints() end
	function r:SetPoint() end
	function r:Hide() end
	function r:SetAlpha(a) self.alpha = a end
	return r
end

function CreateFrame()
	local f = {}
	function f:SetScript() end
	function f:RegisterEvent() end
	function f:UnregisterEvent() end
	return f
end

READY, EVENTS, ERRORS = {}, {}, {}
-- the parts of Cooldown.lua's icon update this test needs: a spent timer on its lane goes to
-- its Ready frame (with the ready sound)
ICON_UPDATE = function(f)
	if f.icon:GetParent() == CDTL3_Lane_1 and f.data["currentCD"] < 0 then
		READY[#READY + 1] = f.data["type"] .. ":" .. f.data["name"]
		f.icon:SetParent(CDTL3_Ready_1_MF)
	end
end

CDTL3 = {
	retailAPI = true, isForever = true, tocversion = 11507, enabled = true, combat = false,
	player = { guid = "Player-1" }, cooldowns = {}, recentAuras = {}, auraExpiry = {}, tracking = {},
	Compat = {
		IsSpellKnown = function(id) return KNOWN[id] or false end,
		IsSpellKnownOrOverridesKnown = function(id) return KNOWN[id] or OVERRIDES[id] or false end,
		GetItemSpell = function() return nil end,
	},
	IconFx = { Started = function() end, Ended = function() end, PollCharges = function() end, CopyEntry = function() end },
}
function CDTL3:Print() end
-- GetSpellCooldown and AuraExists log every hidden read in combat by design; anything else is
-- a failure
function CDTL3:LogFailure(place, err)
	if place ~= "GetSpellCooldown" and place ~= "AuraExists" then ERRORS[#ERRORS + 1] = tostring(place) .. ": " .. tostring(err) end
end
function CDTL3:GetCharacterData() end
function CDTL3:GetSpellInfo(id) return SPELLS[id], 1, 1 end
function CDTL3:IsIgnored(s) return s["ignored"] and true or false end
function CDTL3:CheckEdgeCases() end
function CDTL3:IsUsedBy() return true end
function CDTL3:AddUsedBy() end
function CDTL3:GetItemSpell() return nil end
function CDTL3:NewSpellEntry() return nil end
function CDTL3:SaveNewEntry() return nil end
function CDTL3:ApplyEntryDefaults(s) return s end
function CDTL3:IgnoredByDefault() return true end
function CDTL3:GetSpellLink() return "" end
function CDTL3:ApplyCombatVisibility() end
function CDTL3:RefreshIcon() end
function CDTL3:RefreshBar() end
function CDTL3:ScanSharedSpellCooldown() end
function CDTL3:FireTimerIfHeldOver() end
function CDTL3:FireTimer(message, f)
	EVENTS[#EVENTS + 1] = message .. ":" .. f.data["type"] .. ":" .. f.data["name"]
	if message == "CDTL3_TimerStarted" then f.pubLive = true elseif message == "CDTL3_TimerEnded" then f.pubLive = nil end
end
local uid = 0
function CDTL3:GetUID() uid = uid + 1; return uid end
-- the fields of Cooldown.lua's CreateCooldown that the spell and buff paths read
function CDTL3:CreateCooldown(UID, cdType, s)
	local f = { updateCount = 0, data = {
		uid = UID, id = s["id"], type = cdType, name = s["name"], enabled = true, ignored = s["ignored"],
		lane = s["lane"], barFrame = s["barFrame"], readyFrame = s["readyFrame"],
		baseCD = s["bCD"] / 1000, currentCD = s["bCD"] / 1000, overrideCD = false, stacks = 0,
	} }
	if s["setCustomCD"] then
		f.data["setCustomCD"] = s["setCustomCD"]
		if s["customCDTime"] then
			f.data["customCDTime"] = s["customCDTime"]
			f.data["baseCD"] = s["customCDTime"] / 1000
		end
	end
	f.icon = region()
	f.bar = region()
	f.bar.bar = { SetMinMaxValues = function() end }
	CDTL3:SendToLane(f)
	CDTL3:SendToBarFrame(f)
	table.insert(CDTL3.cooldowns, f)
	return f
end

-- the owner's setup: Filters > Spells > Seal of Command (and Righteousness): Ignored off,
-- Custom CD 30, Custom CD on; Judgement as a normal cooldown. Buffs: the seals' buffs, tracked
-- or ignored per scenario. The spell lists of Data.lua are the real ones for the class (a Paladin
-- unless opts.class says otherwise), as GetCharacterData loads them on WoW: Forever; with
-- opts.gore a Gore Drinker buff entry is saved (tracked, not ignored) and the talent is known.
-- With opts.ranks the Paladin also knows the higher ranks of Seal of Command and Seal of
-- Righteousness and both ranks of Hammer of Justice (saved by its rank 1), all in the spellbook.
function Setup(opts)
	NOW = 100
	SECRET_CD, SECRET_AURAS, IN_COMBAT = false, false, false
	COOLDOWNS, GCD_START, GCD_END = {}, -100, -100
	AURAS, NEXT_AURA = {}, 1
	READY, EVENTS, ERRORS = {}, {}, {}
	CDTL3.cooldowns, CDTL3.recentAuras, CDTL3.auraExpiry = {}, {}, {}
	CDTL3.spellCastTimes, CDTL3.spellBaseCDs = {}, {}
	CDTL3.combat = false
	CDTL3.spellData = CDTL3:GetAllSpellData(opts.class or "PALADIN", "Human")
	KNOWN = { [20375] = true, [20154] = true, [20271] = true }
	OVERRIDES = {}
	SPELLBOOK = { 20154, 20375, 20271 }
	if opts.ranks then
		KNOWN[20915], KNOWN[20287], KNOWN[853], KNOWN[5588] = true, true, true, true
		SPELLBOOK = { 20154, 20287, 20375, 20915, 20271, 853, 5588 }
	end
	if opts.class == "WARRIOR" then
		KNOWN = { [23881] = true, [2687] = true, [18499] = true, [12292] = true, [90001] = true }
	end
	TALENTS = { [1323967] = opts.gore and true or nil }
	local function spell(id, name, custom)
		return { id = id, name = name, type = "spells", ignored = false, enabled = true, bCD = custom and 0 or 10000,
			setCustomCD = custom, customCDTime = custom and 30000 or nil, lane = 1, barFrame = 1, readyFrame = 1 }
	end
	local function buff(id, name)
		return { id = id, name = name, type = "buffs", ignored = not opts.buffs, enabled = true, bCD = 30000,
			lane = 1, barFrame = 1, readyFrame = 1 }
	end
	CDTL3.db = { profile = {
		global = {
			debugMode = false, customDetection = false, detectSharedCD = false, hideOutOfCombat = false,
			spells = { enabled = true }, items = { enabled = true }, customs = { enabled = true },
			buffs = { enabled = true, onlyPlayer = true }, debuffs = { enabled = true, onlyPlayer = true },
			combatTimers = { enabled = opts.ct and true or false, hideBlizzardBars = false },
		},
		tables = {
			spells = { spell(20375, "Seal of Command", true), spell(20154, "Seal of Righteousness", true), spell(20271, "Judgement", false),
				opts.ranks and { id = 853, name = "Hammer of Justice", type = "spells", ignored = false, enabled = true, bCD = 60000,
					lane = 1, barFrame = 1, readyFrame = 1 } or nil },
			buffs = { buff(20375, "Seal of Command"), buff(20154, "Seal of Righteousness"),
				opts.gore and { id = 1323969, name = "Gore Drinker", type = "buffs", ignored = false, enabled = true,
					bCD = 8000, lane = 1, barFrame = 1, readyFrame = 1 } or nil },
			debuffs = {}, items = {}, customs = {}, detected = {},
		},
	} }
end
