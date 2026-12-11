CDTL3 3.3.2: personal build on the CDTL3 release 3.3.2 for WoW Forever, the released addon plus five local patches.

New from the release, in one sentence: on WoW Forever a cooldown no longer shows Ready a second after you use it once you've learned a higher rank of the spell (Shank Rank 2 was the first report), because a spell's timer now follows the rank you cast (and the spellbook's rank of a spell that is cooling down); a Custom CD Time set as a workaround can be turned off again.

- **Seal switch** – casting a seal from the spellbook ends the other seals' timers (spell and buff) straight into the holding area, in any client language, whichever rank of the seal you cast. A late proc of the old seal ends nothing, brings nothing back and doesn't change which rank the seal's timer follows. A Custom CD Time on a seal (Seal of Command, 30 s) still counts from your own cast of the seal, whichever rank. The release's Gore Drinker timer runs for every cast as in the release; no seal starts it.
- **Hide while casting** – Global option, off by default: lanes, bar frames and ready frames fade while you cast or channel and come back when the cast ends, is interrupted or fails. It works on top of each frame's *Show* setting, *Always* included, dims frames set to *Dim instead of hide*, and uses each frame's own *Show and hide* animation. CDTL3 3.3.2 leaves this place unchanged.
- **Flight timers off by default** – the flight countdown no longer starts unless you switch it on: `/cdtl3`, *Global* tab, *Flight timers*. A profile that never touched the switch is off; once switched on it stays on.
- **No automatic What's new** – CDTL3 3.3.2 still opens its What's new window by itself for any profile that last saw a version older than 3.3, and since this build never marks a version as seen by itself, that can be yours; this build doesn't, neither after an update nor on a new profile. `/cdtl3 whatsnew` (or *Run* on the *Help* tab) opens it; its question about the next login does nothing. A first install still gets the short tour.
- **Effect strip tolerates hidden geometry** – the effect strip (*Show effect on target*) on an icon that follows a combat timer no longer throws and breaks off that icon's update, but takes its width from the lane's icon size. CDTL3 3.3.2 leaves this place unchanged, so the patch stays.

No patch was dropped this time: the release does none of the five itself.

Install the folder `CooldownTimeline3` from the zip into `Interface\AddOns`, or update through WoWUp.
