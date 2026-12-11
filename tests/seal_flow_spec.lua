-- Seal scenarios on the real addon code (after seal_flow_env.lua and the extracted code).
-- COOLDOWN_UPDATE is Cooldown.lua's private.CooldownUpdate, CT the combat timers module.
local function check(c, m) RESULTS[#RESULTS + 1] = (c and "ok   " or "FAIL ") .. m end
local CT = CDTL3.CombatTimers
local SOC, SOR, PROC, JUDGE = 20375, 20154, 20424, 20271

local function frame(name, kind) return CDTL3:GetExistingCooldown(name, kind) end
local function onLane(f) return f ~= nil and f.icon:GetParent() == CDTL3_Lane_1 and f.bar:GetParent() == CDTL3_BarFrame_1_MF end
local function held(f)
	return f ~= nil and f.icon:GetParent() == CDTL3_Active_Icon_Holding and f.bar:GetParent() == CDTL3_Bar_Holding
		and f.data["currentCD"] < 0
end
local function left(f) return f and f.data["currentCD"] or -99 end
local function near(a, b, tol) return math.abs(a - b) <= (tol or 0.6) end
local function count(list, entry) local n = 0; for _, e in ipairs(list) do if e == entry then n = n + 1 end end return n end
local function riding(f) return f ~= nil and f.ct ~= nil and f.ct.riding == true end

local DT = 1 / 30
-- every frame: each cooldown's OnUpdate (the poll re-reads the game every 50 frames) and the
-- combat timers' own OnUpdate; watch(f) runs after each frame
local function run(sec, watch)
	for _ = 1, math.floor(sec / DT + 0.5) do
		NOW = NOW + DT
		for _, f in ipairs(CDTL3.cooldowns) do COOLDOWN_UPDATE(f, DT) end
		if CT.internal.eventFrame then CT.internal.OnUpdate(DT) end
		if watch then watch() end
	end
end

local function fireCast(id)
	CDTL3:UNIT_SPELLCAST_SUCCEEDED("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. id .. "-" .. NOW, id)
end

-- a cast from the spellbook: GCD, the game swaps the seal aura, then (or first) the events
local function cast(id, auraFirst)
	GCD_START, GCD_END = NOW, NOW + 1.5
	local name = SPELLS[id]
	local added, removed = {}, {}
	if name:find("^Seal of ") then
		for i = #AURAS, 1, -1 do
			if AURAS[i].name ~= name then
				removed[#removed + 1] = AURAS[i].auraInstanceID
				table.remove(AURAS, i)
			end
		end
		local a = nil
		for _, x in ipairs(AURAS) do if x.name == name then a = x end end
		if a then
			removed[#removed + 1] = a.auraInstanceID
			for i, x in ipairs(AURAS) do if x == a then table.remove(AURAS, i) end end
		end
		a = { auraInstanceID = NEXT_AURA, name = name, spellId = id, duration = 30, expirationTime = NOW + 30,
			sourceUnit = "player", isHarmful = false, applications = 0, icon = 1 }
		NEXT_AURA = NEXT_AURA + 1
		AURAS[#AURAS + 1] = a
		added[1] = HandOut(a)
	elseif id == JUDGE then
		COOLDOWNS[id] = { start = NOW, dur = 10 }
	end
	local info = { addedAuras = added, removedAuraInstanceIDs = removed, updatedAuraInstanceIDs = {} }
	if auraFirst then CDTL3:UNIT_AURA("UNIT_AURA", "player", info) end
	fireCast(id)
	if not auraFirst then CDTL3:UNIT_AURA("UNIT_AURA", "player", info) end
end

local function enterCombat()
	IN_COMBAT, SECRET_CD, SECRET_AURAS = true, true, true
	CDTL3:PLAYER_REGEN_DISABLED()
	CT.internal.OnEvent("PLAYER_REGEN_DISABLED")
end
local function leaveCombat()
	IN_COMBAT, SECRET_CD, SECRET_AURAS = false, false, false
	CDTL3:PLAYER_REGEN_ENABLED()	-- rescans the auras (UNIT_AURA full update)
	CT.internal.OnEvent("PLAYER_REGEN_ENABLED")
end

-- (1) Custom CD 30 on a spell without a cooldown (the dropped patch Seal as custom cooldown, now
-- the release's private.CustomCDStart): 30 s from the player's own cast, past the GCD and in
-- combat; a recast restarts it. A fallback test against the release's code.
for _, combat in ipairs({ false, true }) do
for _, ct in ipairs({ false, true }) do
	local tag = string.format("custom CD combat=%s ct=%s:", tostring(combat), tostring(ct))
	Setup({ ct = ct, buffs = false })
	if combat then enterCombat() end
	local t0 = NOW
	cast(SOC)
	local soc = frame("Seal of Command", "spells")
	check(onLane(soc) and near(left(soc), 30, 0.05), tag .. " cast puts the seal on its lane at 30 s (" .. left(soc) .. ")")
	check(CDTL3.spellCastTimes[SOC] == t0, tag .. " the cast time is recorded")
	run(0.5)
	check(onLane(soc) and near(left(soc), 29.5), tag .. " during the GCD: 29.5 s left (" .. left(soc) .. ")")
	run(2.5)
	check(onLane(soc) and near(left(soc), 27), tag .. " after the GCD the seal keeps counting (" .. left(soc) .. ")")
	run(26)
	check(onLane(soc) and near(left(soc), 1), tag .. " at 29 s still on the lane (" .. left(soc) .. ")")
	check(not riding(soc), tag .. " a Custom CD Time never rides the game's timer")
	run(1.6)
	check(count(READY, "spells:Seal of Command") == 1, tag .. " at 30 s the seal goes to Ready once")
	-- recast: restarts from the new cast
	cast(SOC); run(10); cast(SOC)
	local t1 = NOW
	run(25)
	check(onLane(soc) and near(left(soc), 5), tag .. " a recast restarts the 30 s (" .. left(soc) .. ")")
	check(CDTL3.spellCastTimes[SOC] == t1, tag .. " the recast's time counts")
	check(count(READY, "spells:Seal of Command") == 1, tag .. " no Ready before the recast's 30 s are up")
	run(5.6)
	check(count(READY, "spells:Seal of Command") == 2, tag .. " Ready 30 s after the last recast")
	check(#ERRORS == 0, tag .. " no failures logged (" .. tostring(ERRORS[1]) .. ")")
end end

-- private.CustomCDStart on its own: a missing or 0 start counts from the cast, a real start wins
Setup({})
CDTL3.spellCastTimes = { [SOC] = 42 }
check(CUSTOM_CD_START({ id = SOC }, 0) == 42 and CUSTOM_CD_START({ id = SOC }, nil) == 42,
	"CustomCDStart: start 0 or nil counts from the last cast")
check(CUSTOM_CD_START({ id = SOC }, 77) == 77, "CustomCDStart: a real start from the game wins")
check(CUSTOM_CD_START({ id = SOR }, 0) == 0, "CustomCDStart: without a cast time the start stays 0")

-- (2) seal switch: in and out of combat, combat timers on and off, the seals' buffs tracked or
-- ignored, the aura event before or after the cast event
for _, combat in ipairs({ false, true }) do
for _, ct in ipairs({ false, true }) do
for _, buffs in ipairs({ false, true }) do
for _, auraFirst in ipairs({ false, true }) do
	local tag = string.format("switch combat=%s ct=%s buffs=%s auraFirst=%s:", tostring(combat), tostring(ct), tostring(buffs), tostring(auraFirst))
	Setup({ ct = ct, buffs = buffs })
	if combat then enterCombat() end
	cast(JUDGE, auraFirst)
	cast(SOC, auraFirst)
	local soc, judge = frame("Seal of Command", "spells"), frame("Judgement", "spells")
	local socBuff = frame("Seal of Command", "buffs")
	check(onLane(soc) and onLane(judge), tag .. " Seal of Command and Judgement run")
	check(buffs == (socBuff ~= nil and onLane(socBuff)), tag .. " the seal's buff shows when tracked")
	run(3)
	-- the combat timers really run here: in combat Judgement rides the game's own timer
	check(riding(judge) == (combat and ct), tag .. " Judgement rides the game's timer only in combat with combat timers on")

	-- a proc of the active seal (its own spell ID) restarts nothing and ends nothing
	local before, beforeBuff = left(soc), left(socBuff)
	fireCast(PROC)
	run(DT)
	check(onLane(soc) and left(soc) < before, tag .. " a proc of the active seal doesn't restart its timer")
	if buffs then check(onLane(socBuff) and left(socBuff) < beforeBuff, tag .. " a proc doesn't restart the seal's buff") end

	-- the switch
	local endedBefore = count(EVENTS, "CDTL3_TimerEnded:spells:Seal of Command")
	cast(SOR, auraFirst)
	local sor, sorBuff = frame("Seal of Righteousness", "spells"), frame("Seal of Righteousness", "buffs")
	check(held(soc), tag .. " casting another seal sends the old seal's timer to holding")
	check(onLane(sor) and near(left(sor), 30, 0.05), tag .. " the new seal runs 30 s")
	check(count(READY, "spells:Seal of Command") == 0, tag .. " the old seal goes to no Ready frame (no ready sound)")
	check(count(EVENTS, "CDTL3_TimerEnded:spells:Seal of Command") == endedBefore + 1, tag .. " other addons hear the old timer end")
	check(onLane(judge), tag .. " Judgement is untouched")
	if buffs then
		check(held(socBuff), tag .. " the old seal's buff timer ends too")
		check(onLane(sorBuff), tag .. " the new seal's buff shows")
		check(count(READY, "buffs:Seal of Command") == 0, tag .. " the old seal's buff goes to no Ready frame")
	end

	-- nothing brings the old seal back: a late proc (seal twisting), the cooldown poll (its last
	-- cast is less than 30 s ago, so private.CustomCDStart would give it time left), the combat
	-- timers, the aura events, the end of combat
	local back = false
	local function watch()
		if not held(soc) or (socBuff and buffs and not held(socBuff)) or riding(soc) then back = true end
	end
	fireCast(PROC)
	watch()
	check(not back, tag .. " a late proc of the old seal doesn't bring it back")
	check(onLane(sor) and near(left(sor), 30, 0.05), tag .. " a late proc of the old seal doesn't end the new one")
	run(5, watch)
	CDTL3:UNIT_AURA("UNIT_AURA", "player", nil)	-- full update (zoning, /reload)
	watch()
	if combat then leaveCombat(); watch() end
	run(23, watch)	-- past the old seal's 30 s, short of the new seal's
	check(not back, tag .. " the old seal stays gone until its 30 s would have run out")
	check(count(READY, "spells:Seal of Command") == 0 and count(READY, "buffs:Seal of Command") == 0,
		tag .. " the old seal never reaches Ready")
	check(onLane(judge) or count(READY, "spells:Judgement") == 1, tag .. " Judgement ran its own course")

	-- the old seal cast again restarts its timer and ends the other one
	if combat then enterCombat() end
	cast(SOC, auraFirst)
	check(onLane(soc) and near(left(soc), 30, 0.05), tag .. " the old seal cast again restarts at 30 s (" .. left(soc) .. ")")
	check(held(sor), tag .. " and ends the other seal")
	if buffs then
		check(onLane(socBuff) and held(sorBuff), tag .. " the buffs follow")
	end
	run(3)
	check(onLane(soc) and near(left(soc), 27), tag .. " the restarted seal counts down (" .. left(soc) .. ")")
	check(count(READY, "spells:Seal of Righteousness") == 0, tag .. " the ended seal goes to no Ready frame")
	check(#ERRORS == 0, tag .. " no failures logged (" .. tostring(ERRORS[1]) .. ")")
end end end end

-- (3) the cast handler only ends seal timers for a seal from the spellbook
Setup({ buffs = true })
cast(SOC); run(1)
local soc = frame("Seal of Command", "spells")
KNOWN[SOR] = nil	-- Seal of Righteousness reported as not known (a proc of its own)
fireCast(SOR)
KNOWN[SOR] = true
check(onLane(soc), "a seal that is not in the spellbook ends no other seal")
check(frame("Seal of Righteousness", "spells") == nil, "and starts no spell timer")

-- (4) 3.3.1's Gore Drinker through the merged cast handler: the release's CDTL3:StartBuffFromCast
-- sits after the Seal switch guard, outside it, and runs for every cast as in the release. A Fury
-- Warrior with the talent (the real Warrior list of Data.lua, a saved and tracked Gore Drinker entry)
-- gets an 8 s buff timer from Bloodthirst, Bloodrage, Berserker Rage, Death Wish or Reckless Swings in combat (auras
-- hidden), also from a cast that is not in the spellbook; out of combat UNIT_AURA has the real buff,
-- and without the talent nothing starts.
local BT, BR, BZ, DW, RS, GORE = 23881, 2687, 18499, 12292, 90001, "Gore Drinker"
for _, ct in ipairs({ false, true }) do
	local tag = string.format("Gore Drinker ct=%s:", tostring(ct))
	Setup({ ct = ct, class = "WARRIOR", gore = true })
	fireCast(BT)
	check(frame(GORE, "buffs") == nil, tag .. " out of combat (auras readable) Bloodthirst starts no estimate")
	enterCombat()
	fireCast(BT)
	local gore = frame(GORE, "buffs")
	check(onLane(gore) and near(left(gore), 8, 0.05), tag .. " in combat Bloodthirst starts Gore Drinker at 8 s (" .. left(gore) .. ")")
	run(3)
	check(onLane(gore) and near(left(gore), 5), tag .. " it counts down (" .. left(gore) .. ")")
	for _, id in ipairs({ BR, BZ, DW, RS }) do
		run(1)
		fireCast(id)
		check(onLane(gore) and near(left(gore), 8, 0.05), tag .. " " .. SPELLS[id] .. " restarts it at 8 s (" .. left(gore) .. ")")
	end
	run(2)
	KNOWN[BT] = nil	-- a Bloodthirst the spellbook doesn't report (another rank's ID, a proc)
	fireCast(BT)
	KNOWN[BT] = true
	check(onLane(gore) and near(left(gore), 8, 0.05), tag .. " a cast not from the spellbook restarts it too, as in the release (" .. left(gore) .. ")")
	run(8.6)
	check(count(READY, "buffs:" .. GORE) == 1, tag .. " after 8 s it goes to Ready once")
	check(#ERRORS == 0, tag .. " no failures logged (" .. tostring(ERRORS[1]) .. ")")

	Setup({ ct = ct, class = "WARRIOR", gore = true })
	TALENTS = {}
	enterCombat()
	fireCast(BT)
	check(frame(GORE, "buffs") == nil, tag .. " without the talent Bloodthirst starts nothing")
end

-- (5) the seal guard and the new path together: for a Paladin (the real Paladin list of Data.lua),
-- in combat, neither a seal from the spellbook nor a late proc of the old seal starts anything through
-- the release's CDTL3:StartBuffFromCast, and the old seal's buff stays ended
Setup({ ct = true, buffs = true })
enterCombat()
cast(SOC); run(2); cast(SOR)
local socBuff = frame("Seal of Command", "buffs")
local n = #CDTL3.cooldowns
for _, name in ipairs({ "Seal of Command", "Seal of Righteousness", "Seal of the Crusader", "Seal of Light",
		"Seal of Wisdom", "Seal of Justice", "Seal of Fury" }) do
	CDTL3:StartBuffFromCast(name)
end
check(#CDTL3.cooldowns == n and held(socBuff), "StartBuffFromCast starts nothing for a seal's name")
fireCast(PROC); run(1)
check(#CDTL3.cooldowns == n and held(socBuff), "a late proc of the old seal brings nothing back through the cast handler")
check(#ERRORS == 0, "seal guard with StartBuffFromCast: no failures logged (" .. tostring(ERRORS[1]) .. ")")

-- (6) the spell lists of Data.lua, every class, WoW: Forever or not: no buff that a cast starts
-- (`buff` with `startedBy`, the input of StartBuffFromCast) is a seal or is started by a seal, so the
-- release's call outside the seal guard can't bring an ended seal back. At least one such buff exists
-- (Gore Drinker), so the check isn't empty.
local startedBuffs, sealHits = 0, {}
for _, forever in ipairs({ true, false }) do
	CDTL3.isForever = forever
	for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK",
			"DRUID", "DEATHKNIGHT", "MONK", "DEMONHUNTER", "EVOKER" }) do
		for _, b in ipairs(CDTL3:GetAllSpellData(class, "Human")) do
			if b["startedBy"] then
				startedBuffs = startedBuffs + 1
				if CDTL3:IsSealName(b["name"]) then sealHits[#sealHits + 1] = class .. ":" .. b["name"] end
				for _, cast in ipairs(b["startedBy"]) do
					if CDTL3:IsSealName(cast) then sealHits[#sealHits + 1] = class .. ":" .. b["name"] .. "<" .. cast end
				end
			end
		end
	end
end
CDTL3.isForever = true
check(startedBuffs >= 1, "Data.lua lists buffs started by casts (" .. startedBuffs .. ")")
check(#sealHits == 0, "no buff started by a cast is a seal or started by one (" .. table.concat(sealHits, ", ") .. ")")
check(CDTL3:IsSealName("Seal of Fury") and not CDTL3:IsSealName(GORE), "the check knows the seals (Seal of Fury by the common start) and not Gore Drinker")

-- (7) 3.3.2's CDTL3:FollowRank (Helpers.lua) through the merged cast handler: a saved spell takes the
-- id of the rank cast from the spellbook (IsSpellKnown), its running timer too. Seals have ranks under
-- one name (Seal of Command 20375 and 20915, Seal of Righteousness 20154 and 20287). A seal switch with
-- a higher rank still ends the other seals, and nothing brings an ended seal back or moves its id. A
-- proc (its own spell ID, not in the spellbook) and a rank the client reports only as an override keep
-- the saved id, and a Custom CD Time counts from the seal's own cast whichever rank's id is saved.
local SOC2, SOR2 = 20915, 20287
local function savedID(name) local s = CDTL3:GetSpellSettings(name, "spells"); return s and s["id"] end
local function frameID(f) return f and f.data["id"] end
local function scan() CDTL3:ScanCurrentCooldowns("PALADIN", "Human") end
for _, combat in ipairs({ false, true }) do
for _, ct in ipairs({ false, true }) do
for _, buffs in ipairs({ false, true }) do
	local tag = string.format("ranks combat=%s ct=%s buffs=%s:", tostring(combat), tostring(ct), tostring(buffs))
	Setup({ ct = ct, buffs = buffs, ranks = true })
	if combat then enterCombat() end
	cast(JUDGE)
	cast(SOC)
	local soc, judge = frame("Seal of Command", "spells"), frame("Judgement", "spells")
	local socBuff = frame("Seal of Command", "buffs")
	check(savedID("Seal of Command") == SOC and frameID(soc) == SOC, tag .. " the saved rank cast keeps its id")
	run(5)

	-- a higher rank of the same seal: the saved entry and its running timer follow that rank, and the
	-- timer restarts from this cast (no second timer, nothing ended)
	local n = #CDTL3.cooldowns
	cast(SOC2)
	check(savedID("Seal of Command") == SOC2 and frameID(soc) == SOC2, tag .. " a higher rank moves the saved entry and its timer to that rank")
	check(frame("Seal of Command", "spells") == soc and #CDTL3.cooldowns == n, tag .. " the same timer, no second one")
	check(onLane(soc) and near(left(soc), 30, 0.05), tag .. " and it restarts at 30 s (" .. left(soc) .. ")")
	check(count(READY, "spells:Seal of Command") == 0 and count(EVENTS, "CDTL3_TimerEnded:spells:Seal of Command") == 0,
		tag .. " the seal's own rank change ends nothing")
	if buffs then check(onLane(socBuff), tag .. " its buff keeps showing") end
	run(3)

	-- a proc of the active seal (its own spell ID, not in the spellbook) keeps the saved id, and the
	-- Custom CD keeps counting from the seal's own cast past the next poll
	fireCast(PROC)
	run(2)
	check(savedID("Seal of Command") == SOC2 and frameID(soc) == SOC2, tag .. " a proc keeps the saved id")
	check(onLane(soc) and near(left(soc), 25), tag .. " and the Custom CD counts from the seal's own cast (" .. left(soc) .. ")")

	-- a rank the spellbook doesn't report (as a proc): no id, no timer, no seal ended
	KNOWN[SOR2] = nil
	fireCast(SOR2)
	KNOWN[SOR2] = true
	check(savedID("Seal of Righteousness") == SOR and frame("Seal of Righteousness", "spells") == nil and onLane(soc),
		tag .. " a rank not in the spellbook moves no id, starts nothing and ends no seal")

	-- a rank known only as an override: the release follows no such rank, the saved id stays the other
	-- rank's, and the restarted timer counts from this cast all the same
	KNOWN[SOC] = nil; OVERRIDES[SOC] = true
	run(1)
	cast(SOC)
	KNOWN[SOC] = true; OVERRIDES[SOC] = nil
	check(savedID("Seal of Command") == SOC2 and frameID(soc) == SOC2, tag .. " a rank known only as an override keeps the saved id")
	check(onLane(soc) and near(left(soc), 30, 0.05), tag .. " and restarts the seal (" .. left(soc) .. ")")
	run(4)
	check(onLane(soc) and near(left(soc), 26), tag .. " the Custom CD counts from that cast under the other rank's id (" .. left(soc) .. ")")

	-- the switch to a higher rank of another seal
	local endedBefore = count(EVENTS, "CDTL3_TimerEnded:spells:Seal of Command")
	cast(SOR2)
	local sor, sorBuff = frame("Seal of Righteousness", "spells"), frame("Seal of Righteousness", "buffs")
	check(held(soc), tag .. " a higher rank of another seal sends the old seal's timer to holding")
	check(savedID("Seal of Righteousness") == SOR2 and frameID(sor) == SOR2, tag .. " the new seal's entry and timer take its rank")
	check(onLane(sor) and near(left(sor), 30, 0.05), tag .. " the new seal runs 30 s (" .. left(sor) .. ")")
	check(count(READY, "spells:Seal of Command") == 0, tag .. " the old seal goes to no Ready frame")
	check(count(EVENTS, "CDTL3_TimerEnded:spells:Seal of Command") == endedBefore + 1, tag .. " other addons hear the old timer end")
	check(onLane(judge) or count(READY, "spells:Judgement") == 1, tag .. " Judgement is untouched")
	if buffs then
		check(held(socBuff) and onLane(sorBuff), tag .. " the buffs follow")
	end

	-- nothing brings the old seal back or moves its id: a late proc, the cooldown poll, the combat
	-- timers, aura events, the spellbook scan (both ranks of both seals in it), the end of combat
	local back = false
	local function watch()
		if not held(soc) or (buffs and not held(socBuff)) or riding(soc)
				or savedID("Seal of Command") ~= SOC2 or frameID(soc) ~= SOC2 then
			back = true
		end
	end
	fireCast(PROC)
	watch()
	run(5, watch)
	CDTL3:UNIT_AURA("UNIT_AURA", "player", nil)
	watch()
	scan()
	watch()
	if combat then leaveCombat(); watch(); scan(); watch() end
	run(22, watch)
	check(not back, tag .. " the old seal stays ended with its id")
	check(count(READY, "spells:Seal of Command") == 0 and count(READY, "buffs:Seal of Command") == 0,
		tag .. " the old seal never reaches Ready")
	check(savedID("Seal of Righteousness") == SOR2 and frameID(sor) == SOR2, tag .. " the new seal keeps its rank")
	check(onLane(sor) and near(left(sor), 3), tag .. " its Custom CD counts from its own cast (" .. left(sor) .. ")")
	run(3.6)
	check(count(READY, "spells:Seal of Righteousness") == 1, tag .. " Ready 30 s after its cast, once")

	-- back to rank 1 of the old seal: the id follows back, the timer restarts and counts from this
	-- cast, not from the older cast of the other rank
	if combat then enterCombat() end
	cast(SOC)
	check(savedID("Seal of Command") == SOC and frameID(soc) == SOC, tag .. " rank 1 cast again takes the id back")
	check(onLane(soc) and near(left(soc), 30, 0.05), tag .. " and restarts the seal (" .. left(soc) .. ")")
	run(29)
	check(onLane(soc) and near(left(soc), 1), tag .. " counting from this cast (" .. left(soc) .. ")")
	run(1.6)
	check(count(READY, "spells:Seal of Command") == 1, tag .. " Ready 30 s after it, once")
	check(#ERRORS == 0, tag .. " no failures logged (" .. tostring(ERRORS[1]) .. ")")
end end end

-- (8) the spellbook scan (the release's ScanCurrentCooldowns and ScanSpell, at login, on the Filters
-- rescan and on a rule's rescan) with both ranks of both seals in the spellbook, in either order, in
-- and out of combat, during the GCD and after it: it follows the rank of a spell cooling down for
-- more than 1.5 s (control: Hammer of Justice, saved by rank 1, rank 2 cooling down), but seals have
-- no cooldown past the GCD, so no seal's id moves and no ended seal comes back. This holds only while
-- the client reports no more than the GCD for a seal: a Holy school lockout during the scan is not
-- simulated (README, patch 1, known limit).
local HOJ, HOJ2 = 853, 5588
for _, combat in ipairs({ false, true }) do
for _, order in ipairs({ "up", "down" }) do
	local tag = string.format("scan combat=%s order=%s:", tostring(combat), order)
	Setup({ ct = true, buffs = true, ranks = true })
	if order == "down" then SPELLBOOK = { 5588, 853, 20271, 20915, 20375, 20287, 20154 } end
	if combat then enterCombat() end
	cast(SOC2); run(2); cast(SOR)
	local soc, sor = frame("Seal of Command", "spells"), frame("Seal of Righteousness", "spells")
	local socBuff = frame("Seal of Command", "buffs")
	COOLDOWNS[HOJ2] = { start = NOW - 5, dur = 60 }
	for _, step in ipairs({ "during the GCD", "after the GCD" }) do
		scan()
		local hoj = frame("Hammer of Justice", "spells")
		check(savedID("Hammer of Justice") == HOJ2 and frameID(hoj) == HOJ2 and onLane(hoj),
			tag .. " " .. step .. ": a spell cooling down follows the spellbook's rank (control)")
		check(savedID("Seal of Command") == SOC2 and frameID(soc) == SOC2 and savedID("Seal of Righteousness") == SOR
			and frameID(sor) == SOR, tag .. " " .. step .. ": no seal's id moves")
		check(held(soc) and held(socBuff), tag .. " " .. step .. ": the ended seal stays ended")
		check(onLane(sor), tag .. " " .. step .. ": the active seal keeps running")
		run(2)
	end
	check(onLane(sor) and near(left(sor), 26), tag .. " the active seal counts from its own cast (" .. left(sor) .. ")")
	check(#ERRORS == 0, tag .. " no failures logged (" .. tostring(ERRORS[1]) .. ")")
end end
