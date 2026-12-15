# Whereisdi - Domain Invasion Tracker Addon for Windower

**Author:**  Kosumi (Asura), fixes by Linktri (Asura)<br>
**Version:**  1.4<br>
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

## Commands
1. send: toggles opting in/out of sending Domain Invasion location data.
2. mireu: get the last known Mireu completed time.
3. help: displays help.
4. show: show the DI display on screen (remembered between sessions; checks for a new location once a minute)
5. hide: hide the DI display
6. size: text size of the display (6-24, default 8)
7. font: font of the display (default Grammara)
8. pos: move the display to an x y position (you can also drag it with the mouse)

### Example Commands
```
//di            *Get latest available DI location*
//di send       *Toggle providing Unity data to whereisdi.com*
//di mireu      *Get the last known Mireu defeated time*
//di show       *Show a box displaying DI location*
//di hide       *Hide the DI location box*
//di size 10    *Make the display text bigger*
//di pos 400 300  *Move the display*
```

## On-screen display

`//di show` puts a small display on screen in the EnemyBar2 style (bold outlined text, no background box):

```
Domain Invasion  2m ago
Escha - Zi'Tah  in progress
Next: Escha - Ru'Aun
```

* **Green** zone: DI is in progress there.
* **Gold** zone: DI is starting soon there.
* **Grey**: no recent reports, so the location is unknown.
* **Red**: the whereisdi.com server couldn't be reached.

"2m ago" is how long ago the last report came in. Drag the display with the mouse to move it; the position is saved when you let go.

## Privacy

For the purpose of tracking the Domain Invasion location for each server, this addon sends and receives data to whereisdi.com which is owned and maintained by the author of this addon. 

Data is only sent to whereisdi when a unity message is received that corresponds to one of the Unity leaders messages about Domain Invasion. Player names are hashed before they are sent, so they are not stored as plain text. Note that the hash is unsalted: anyone with a list of character names could hash them and match the results, so treat this as light pseudonymization rather than true anonymity.

You can opt out of providing data to whereisdi.com by entering the command `//di send`.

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
