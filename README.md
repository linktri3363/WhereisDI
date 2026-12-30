> [!CAUTION]
> # 🛑 DO NOT CONTACT ME IN GAME ABOUT THIRD-PARTY CONTENT OR ADD-ONS 🛑
> **This means no tells, no party chat, no linkshell chat. Do not bring it up in game at all.**

# Whereisdi - Domain Invasion Tracker Addon for Windower

**Author:**  Kosumi (Asura), fixes by Linktri (Asura)<br>
**Version:**  1.10<br>
**Date:** December 15, 2026<br>

## Description

Windower addon for getting the current location of the Domain Invasion. The data is crowd sourced from all users of the addon. By default, if it sees the current location of Domain Invasion it will upload it to help other users.

## Installation

* Download the latest version: https://github.com/linktri3363/WhereisDI (original: https://github.com/aphung/whereisdi)
* Copy whereisdi folder into the addons folder in your Windower install directory.
* Manually load the addon using `//lua l whereisdi` or add `lua l whereisdi` in your init.txt file in the scripts/ folder.

## Usage

* Type `//whereisdi` or `//di` to get the current location for your server.
* You may receive an error if either the information server is down or there is not enough data received from other users to provide a reliable location.

## Settings

**Abbreviation:** `//di`

## Control panel

Type `//di config` or click the small **DI** button (bottom-left, in a row with the Hub, EB2, SB and Trust buttons; drop it next to any of them and it snaps flush beside, above or below) to open the control panel. It's built on LinkUI, like MacroBuilder and EnemyBar2's settings window.

* **Top:** live status: the DI location, which Dynamis [D] zones are open (or the next one to open), and when the last check ran / whether checks run where you are.
* **Display:** mode (pop up on changes / always / off), pop-up length, Dynamis on or off, font, text size, a **Show it** preview button, and a **Reset** button for the display position.
* **Checking:** towns-and-DI-zones only, a **Check** button that checks right now, and sharing DI reports.
* **One-Touch Button:** show or hide the DI button, lock it in place.

Click a setting to change it; for choices and fonts, right-click goes back one. Hover a setting to see what it does. Drag the title bar to move the panel. `//di button` shows or hides the DI button (`//di button lock|unlock|reset`).

## Commands
1. config: open the control panel.
2. send: toggles opting in/out of sending Domain Invasion location data.
3. mireu: get the last known Mireu completed time.
4. dyna: list the Dynamis Divergence [D] zones and their status in chat. `//di dyna on` / `//di dyna off` shows or hides them on the display (on by default).
5. help: displays help.
6. popup [seconds]: (default) the display pops up for 30 seconds whenever the DI location or status changes, then hides itself. Add a number to change how long it stays up.
7. show: keep the DI display on screen all the time
8. hide: turn the display off completely
9. town [on|off]: only check for DI updates while you're in a town or a DI zone (Escha - Zi'Tah, Escha - Ru'Aun, Reisenjima). On by default. `//di` by itself still checks anywhere.
10. size: text size of the display (6-24, default 8)
11. font: font of the display (default Grammara)
12. pos: move the display to an x y position (you can also drag it with the mouse)
13. button [lock|unlock|reset]: show or hide the DI button, lock it, or move it back to its starting spot

### Example Commands
```
//di            *Get latest available DI location*
//di send       *Toggle providing Unity data to whereisdi.com*
//di mireu      *Get the last known Mireu defeated time*
//di dyna       *List Dynamis [D] zone status in chat*
//di config     *Open the control panel*
//di popup      *Pop the display up for 30s when DI changes (default)*
//di popup 60   *Same, but stay up for 60s*
//di show       *Keep the display on screen*
//di hide       *Turn the display off*
//di town off   *Check for updates everywhere, not just in towns*
//di size 10    *Make the display text bigger*
//di pos 400 300  *Move the display*
```

## On-screen display

By default the display pops up for 30 seconds whenever DI moves to a new zone or changes status (for example from "starting soon" to "in progress"), then hides itself. It also pops up when you log in and when you type `//di`. Server errors and "unknown" results don't make it pop up. Use `//di show` to keep it on screen, or `//di hide` to turn it off.

**Idle:** if you do nothing for 5 minutes (no keys, mouse, chat or commands, and your character doesn't move or change status), the addon stops checking and the display just says `Domain Invasion  Idle`. As soon as you do anything it checks again right away. This can't be turned off, so an AFK character never keeps pinging the sites.

It's drawn in the EnemyBar2 style (bold outlined text, no background box):

```
Domain Invasion  2m ago
Escha - Zi'Tah  in progress
Next: Escha - Ru'Aun
Dynamis [D]
San d'Oria  can't enter
Bastok  open 28m
Windurst  in 2m
Jeuno  in 32m
```

* **Green** zone: DI is in progress there.
* **Gold** zone: DI is starting soon there.
* **Grey**: no recent reports, so the location is unknown.
* **Red**: the whereisdi.com server couldn't be reached.

The **Dynamis [D]** lines come from [whereisdyna.dtrm.uk](https://whereisdyna.dtrm.uk/), which follows the published Dynamis Divergence schedule (the same for every server). Green means open, gold means it opens within 10 minutes, grey means closed or active but no longer enterable. A zone can close early if its Wave 2 boss is defeated, which the schedule can't know about. The display also pops up when a Dynamis [D] zone opens. If the tracker can't be reached, the last good schedule stays up for 10 minutes before showing "unavailable".

"2m ago" is how long ago the last report came in. Drag the display with the mouse to move it; the position is saved when you let go.

## Privacy

For the purpose of tracking the Domain Invasion location for each server, this addon sends and receives data to whereisdi.com which is owned and maintained by the author of this addon. 

Data is only sent to whereisdi when a unity message is received that corresponds to one of the Unity leaders messages about Domain Invasion. Player names are hashed before they are sent, so they are not stored as plain text. Note that the hash is unsalted: anyone with a list of character names could hash them and match the results, so treat this as light pseudonymization rather than true anonymity.

You can opt out of providing data to whereisdi.com by entering the command `//di send`.

## Changes in 1.10 (Linktri)

* Idle: after 5 minutes with no activity (keys, mouse, typed chat or commands, zoning, or your character moving or changing status), background checks stop and the display shows "Idle". Any activity resumes checks immediately. Always on; there is no setting for it.
* The control panel's status line shows when you're idle.

## Changes in 1.9 (Linktri)

* Control panel (`//di config` or the DI button), built on LinkUI 1.5.0: live status plus every setting, with Check now, Preview and Reset buttons.
* Each line of the display is now one color: the time or status matches its zone ("Bastok  open 46m" is all green), and "2m ago" matches the Domain Invasion title.

## Changes in 1.8 (Linktri)

* Dynamis Divergence [D] status from whereisdyna.dtrm.uk on the display, with live countdowns, and a popup when a zone opens.
* `//di dyna` lists the zones in chat; `//di dyna on|off` shows or hides them on the display.
* Dynamis is checked in the same cycle as DI (same town-only rule), so there's still one pause per check, just slightly longer.

## Changes in 1.7 (Linktri)

* Town-only checks now also run in the three DI zones: Escha - Zi'Tah, Escha - Ru'Aun and Reisenjima.

## Changes in 1.6 (Linktri)

* Each check for a new DI location briefly pauses the game while it waits for the server, so by default the addon now only checks while you're in a town (all cities, outposts like Selbina and Norg, Whitegate, Adoulin, Tavnazian Safehold, the [S] cities, Mog Garden, Leafallia, Celennia Memorial Library and Chocobo Circuit). It checks right away when you arrive in a town, then once a minute.
* `//di town` toggles this; `//di town off` checks everywhere as in 1.5.
* Uploading DI messages from Unity chat still works anywhere.

## Changes in 1.5 (Linktri)

* The display is now on by default in popup mode: it appears for 30 seconds when the DI location or status changes, then hides.
* `//di popup [seconds]`, `//di show` (always on) and `//di hide` (off) choose the mode; the choice is saved.
* While the display is on in either mode, the addon checks for a new location once a minute.

## Changes in 1.4 (Linktri)

* New on-screen display in the EnemyBar2 style: Grammara 8, bold with an outline, no background, colour-coded by DI status, with the "next" zone on its own line.
* New commands: `//di size`, `//di font`, `//di pos`. Drag to move.
* Your old box position carries over from 1.3.

## Changes in 1.3 (Linktri)

* Web requests time out after 5 seconds, so a slow or offline server can no longer freeze the game for up to a minute.
* The on-screen box checks for a new location once a minute instead of every ~12 seconds.
* The same DI message is uploaded at most once every 5 minutes.
* Bad or unexpected server responses show a message instead of causing Lua errors.
* The box now uses your saved position and style settings, and `show`/`hide` is remembered after a reload.
* The box timer shows hours correctly and is blank when there's no current location.
* Date handling no longer depends on `os.date('%z')` (which some Windows setups report as a zone name) and accepts dates with or without milliseconds.
* Version number corrected; `data/settings.xml` is no longer tracked in the repo.

## Credits

Thanks to the following libraries:

sha2.lua - https://github.com/Egor-Skriptunoff/pure_lua_SHA <br>
json.lua - https://gist.github.com/tylerneylon/59f4bcf316be525b30ab
