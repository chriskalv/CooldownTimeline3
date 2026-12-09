CDTL3 3.3.1: personal build on the CDTL3 release 3.3.1 for WoW Forever, the released addon plus five local patches.

New from the release, in one sentence: each of the four frames of Blizzard's Cooldown Manager (Essential cooldowns, Utility cooldowns, Tracked Buffs, Tracked Bars) can be hidden on its own under *Global > Blizzard's Cooldown Manager*, Hide Tracked Bars now works with combat timers on or off, and Fury Warriors with the Gore Drinker talent get an estimated 8 s Gore Drinker buff timer from Bloodthirst, Bloodrage, Berserker Rage, Death Wish or Reckless Swings.

- **Seal switch** – casting a seal from the spellbook ends the other seals' timers (spell and buff) straight into the holding area, in any client language. A late proc of the old seal ends nothing and brings nothing back. The release's new Gore Drinker timer runs for every cast as in the release; no seal starts it, so it brings no ended seal back either.
- **Hide while casting** – Global option, off by default: lanes, bar frames and ready frames fade while you cast or channel and come back when the cast ends, is interrupted or fails. It works on top of each frame's *Show* setting, *Always* included, dims frames set to *Dim instead of hide*, and uses each frame's own *Show and hide* animation. The new Cooldown Manager switches hide Blizzard's frames, not CDTL3's, and don't touch this option.
- **Flight timers off by default** – the flight countdown no longer starts unless you switch it on: `/cdtl3`, *Global* tab, *Flight timers*. A profile that never touched the switch is off; once switched on it stays on.
- **No automatic What's new** – CDTL3 3.3.1 still opens its What's new window by itself for any profile that last saw a version older than 3.3, and since this build never marks a version as seen by itself, that can be yours; this build doesn't, neither after an update nor on a new profile. `/cdtl3 whatsnew` (or *Run* on the *Help* tab) opens it; its question about the next login does nothing. A first install still gets the short tour.
- **Effect strip tolerates hidden geometry** – the effect strip (*Show effect on target*) on an icon that follows a combat timer no longer throws and breaks off that icon's update, but takes its width from the lane's icon size. CDTL3 3.3.1 leaves this place unchanged, so the patch stays.

No patch was dropped this time: the release does none of the five itself.

Install the folder `CooldownTimeline3` from the zip into `Interface\AddOns`, or update through WoWUp.
