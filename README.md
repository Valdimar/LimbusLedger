# LimbusLedger

Tracks the four treasure chests in Apollyon and Temenos and shows which one gave the bonus units
(5,000 instead of 3,000), with a ledger of every run: stats per character, history, and undo for a
wrong result. Drawn with [nui](https://github.com/jintawk/nui) as one of the game's own windows
(the same library PREMAforge uses), with the plain text overlay as a fallback.

The addon is the [`LimbusLedger`](LimbusLedger) folder of this repo; the paths below (`plugin/`,
`libs/`, `data/`) are inside it.

**Author:** Valdimar @ Phoenix  **Version:** 3.2  **Commands:** `//lim`, `//limbusledger`

Started as Kaius @ Bahamut's LimbusHelper 1.06 ([djlabbe/LimbusHelper](https://github.com/djlabbe/LimbusHelper))
and was called LimbusHelper up to 2.0. On GitHub: [Valdimar/LimbusLedger](https://github.com/Valdimar/LimbusLedger).

> Status: untested in game. The Lua was run headless against a stand-in for Windower and nui
> (every state of the window, dragging, zoning, cutscenes, the fallback, the data import), but
> nothing here has been on a live client yet. If the window looks wrong, `//lim ui` says what nui
> is doing; `//lim ui text` switches to the text overlay.

## Version

**3.2.** Each update goes up by 0.1 (3.3, 3.4, ...). The zip is named to match
(`LimbusLedger-v3.2.zip`), and `//lua list` shows the same number in game. On load, chat shows:

```
[LimbusLedger] Author: Valdimar @ Phoenix v3.2  -  //lim help for commands
```

## Update check

A few seconds after you log in, LimbusLedger checks GitHub once and always says in chat how it
went:

- **Up to date:** `[LimbusLedger] Up to date (version 3.2).`
- **Update available**, in a different colour so it stands out:
  `[LimbusLedger] UPDATE AVAILABLE: version X.Y is out (you have 3.2). Get it from github.com/Valdimar/LimbusLedger`
- **Newer than GitHub** (an update that hasn't been released yet).
- **Couldn't check** (no HTTPS support, or GitHub didn't answer).

The game can pause for a moment while it checks (at most 3 seconds, usually much less). Reload the
addon to check again.

## Install

1. Unzip `LimbusLedger-v<version>.zip` into `Windower4/addons/`. You get `addons/LimbusLedger/`.
   Or from GitHub: download the repo (Code > Download ZIP) and copy its `LimbusLedger` folder
   into `Windower4/addons/`.
2. **Build the DLL** (below). It goes in `LimbusLedger/libs/_limbusledger.dll`. LimbusHelper's or
   PREMAforge's DLL won't work here: the name is part of the DLL.
3. In game: `//lua unload limbushelper` if it's running, then `//lua load LimbusLedger`. To load
   it every time, change `lua load limbushelper` to `lua load LimbusLedger` in
   `Windower4/scripts/init.txt`.

**Coming from LimbusHelper:** the first time it loads, LimbusLedger copies your settings, saved
chests and run history from `addons/LimbusHelper/data/` (chat says how many files). The old files
aren't changed; once it has them you can delete the `LimbusHelper` folder. Load only one of the two.

**Updating:** unzip over the old copy and `//lua r limbusledger`. Your data in `data/` is kept.
Rebuild the DLL only when `plugin/` changes: the DLL keeps its own number (2.1, in
`plugin/LimbusLedgerModule.cpp`), so 2.2 needs no rebuild.

**`//lim` clash:** if you also run an addon that uses `//lim` (Light Luggage does), one of them
takes the command. Use `//limbusledger` then, or unload the other.

## Building the DLL

nui is a C++ library, compiled into this addon's own DLL: no installer, nothing shared with other
addons. The source is in `plugin/`: `LimbusLedgerModule.cpp` plus `plugin/nui/`, an unchanged copy
of nui 1.3.1 (`plugin/NUI-VERSION`).

You need MinGW-w64 for **32-bit** Windows (the game is 32-bit). If you built PREMAforge's DLL,
you already have it.

**Windows (MSYS2):**

1. Install MSYS2 from [msys2.org](https://www.msys2.org/).
2. Open **MSYS2 MINGW32** from the Start menu and run `pacman -S mingw-w64-i686-gcc` (once).
3. Unload the addon if it's loaded (`//lua unload limbusledger`): the game locks a loaded DLL.
4. Either double-click `plugin/build.bat`, or in the MSYS2 MINGW32 window run
   `sh /c/path/to/Windower4/addons/LimbusLedger/plugin/build.sh`.

**Linux or WSL:** `sudo apt install g++-mingw-w64-i686`, then `sh plugin/build.sh`.

It prints `built libs/_limbusledger.dll` (about 1.4 MB).

## The window

Appears in Apollyon (NW, SW, NE, SE) and Temenos (N, W, E, C). The zone's name sits on the
frame, the way the game titles its own windows.

```
 .---------------------------------- Apollyon ---.
 |   NW  Opened    [#][#][#][#][#]               |
 |   SW  Unopened  [#][ ][ ][ ]                  |
 | > NE  Opened    [#][#][ ][ ][ ]               |
 |   SE  Unopened  [ ][ ][ ][ ]                  |
 |-----------------------------------------------|
 | 2 chests left                  Code  |
 '-----------------------------------------------'
```

- **One row per chest:**

  | Colour | Meaning |
  | --- | --- |
  | Red **Unopened** | not opened yet |
  | Green **Opened** | gave the standard 3,000 |
  | Gold **BONUS!** | gave the bonus |
  | Orange **Bonus?** | the last unopened chest after three standard ones |

  `>` and a faint highlight mark the chest nearest to you.
- **Floor cards:** each row has a square per floor card of that sector (the Temporary items you
  get for clearing a floor), filled green as the card lands in your Temporary bag. Temenos: N, W
  and E F1-4, C F1-3. Apollyon: NW 1-5, SW 1-4, NE 1-5, SE 1-4. The game has items for higher
  floors (towers to F7, Central F4); if you ever hold one, that row grows a square for it. Cards
  are Temporary items, so the squares empty when you leave the zone. Shown by default;
  `//lim cards off` hides them (and the window gets narrower).
- **Bottom line:** what's next: `Open a chest to start`, `2 chests left`,
  `NE is the bonus?`, `Bonus! Resets in 5s`. **Code** at its right end is
  this zone's Temenos / Apollyon Code (a Temporary item): **green** while you hold one, **grey**
  when you don't. In the both-zones view it's beside each zone's name. Shown by default;
  `//lim code off` hides it.

The window is the same size whatever it shows, so nothing jumps around as chests open. After a
bonus, tracking resets 5 seconds later; if you leave the zone or reset by hand before then, the
countdown is cancelled.

- **Drag it** by holding the left mouse button anywhere on it. The spot is saved (separately from
  the text overlay's). Clicks on the window don't reach the game.
- **Size:** drawn at the game's UI scale by default, so on a 4K screen with a 1920-wide UI it's
  twice as big, like the game's own windows. `//lim scale one` draws 1:1 screen pixels, or give a
  number (`//lim scale 1.5`).
- **Window style:** follows the one you pick in the game's config menu.
- **Hides** while you zone (from leaving until the next zone loads) and during cutscenes.
- `//lim show` outside Limbus shows both zones in one window titled Limbus; `//lim hide` hides it
  until `//lim show`.

**Text overlay:** used when the DLL is missing, when nui can't hook the game (a client update it
doesn't know yet; it then says why in chat), or after `//lim ui text`. It shows the same rows in a
plain Windower text box (Consolas, so the columns line up; `//lim font` and `//lim size` change it).
While nui is starting up at login, the text overlay shows until the game window can be drawn.

## How chests are detected

From the chat line `Acquired <Zone> Units: <amount>` (3,000 to 5,000), only when you're within
7 yalms of a chest. A ??? reward away from the chests is ignored and doesn't block the next real
chest. Lines within 10 seconds of a recorded chest are treated as duplicates.

## Commands (`//lim` or `//limbusledger`)

| Command | What it does |
| --- | --- |
| `//lim reset [apollyon\|temenos]` | Reset tracking (the current zone if none given). A partial run with no bonus is logged as "no bonus". |
| `//lim sector <sector>` | Toggle a sector Opened / Unopened |
| `//lim sector <sector> <amount>` | Log a chest by hand; `5000` logs a bonus |
| `//lim stats [name\|all] [apollyon\|temenos]` | Runs, bonus count by sector, how many chests it took to find the bonus, units per run. No name = the character you're on; `all` = one line per character, then combined totals |
| `//lim history [name\|all] [zone] [n]` | Last n runs (default 5, at most 20), bonus marked with `*`; `all` mixes every character's runs by time and shows whose each was |
| `//lim undo` | Take the last run back out of history and put it on the window, to fix a wrong chest (`//lim sector <sector> <amount>`) or clear it (`//lim reset`). If that zone already has chests in the current run, `//lim undo force` replaces them |
| `//lim pos` | Your position and nearest chest |
| `//lim pos <x> <y>` | Move the window |
| `//lim scale ui\|one\|<n>` | Size of the game window: like the game's own (default), 1:1 pixels, or a number (0.5-4) |
| `//lim cards [on\|off]` | The floor card squares (on by default; alone, flips it). Per character |
| `//lim code [on\|off]` | The Code marker (on by default; alone, flips it). Per character |
| `//lim ui [text\|nui]` | How it's drawn now and nui's status / switch (reloads) |
| `//lim size <n>` / `//lim font <name>` | Text overlay only: font size (6-40) / font (keep it fixed-width) |
| `//lim debug` | Toggle logging every incoming chat line to `data/debug_<date>.log` |
| `//lim show` / `hide` | Show (both zones outside Limbus) / hide until `//lim show` |
| `//lim lock` / `unlock` | Stop the window being dragged / allow it again |

Arguments for `stats` and `history` can go in any order (`//lim stats temenos all` works too).
Without a zone, stats show the zone you're in, or both zones outside Limbus. A character
appears once it has a history file, that is, after its first logged run.

## Files

In `data/`, per character:

- `state_<Name>.xml`: current sectors (none / std / bonus) and the opening order
- `history_<Name>.tsv`: one line per run, tab-separated: time, zone, chests in order
  (`NW:3000,SW:3000,SE:5000`), bonus sector (`-` if none), chest count, units
- `debug_<date>.log`: only while `//lim debug` is on

`data/imported_from_limbushelper.txt` marks that the LimbusHelper data was checked, so it is
copied only once.

`data/settings.xml`: `ui` (nui or text), `scale`, the window's position (`win_x`, `win_y`), and
the text overlay's position, font, size and background. **Each character has its own:** a change
(dragging the window, `//lim scale`, `//lim ui`, `//lim font`...) is saved for the character you're
on, in its own section of the file. A character that hasn't changed anything yet uses the shared
`<global>` values (which is where 2.1 and earlier saved everything). Logging in on another
character puts its window where that character left it; if it uses the other mode (text or
window), the addon reloads to switch.

## Nexus

LimbusLedger carries `nexus_client.lua`, so when **Nexus** (the manager for the nui addons) is loaded it
reports in by itself: Nexus decides which window is drawn on top where two overlap (the lower one, so
its frame title isn't covered), and its panel can show, hide, lock and unlock LimbusLedger (`//lim show` / `hide` / `lock` / `unlock`). Nothing is sent anywhere
while Nexus isn't loaded. See Nexus's README.

## Changes in 3.2

- On GitHub ([Valdimar/LimbusLedger](https://github.com/Valdimar/LimbusLedger)). Says in chat
  whether a newer version is out, a few seconds after login (`update_check.lua`, new file).

## Changes in 3.1

- Shorter bottom-line messages (`Bonus! Resets in 5s`, `Bonus! //lim reset`, `NE is the bonus?`,
  `2 chests left`), so the window is about a fifth narrower: the chest rows set its width now.

## Changes in 3.0

- No distances to the chests. The nearest chest is still marked with `>` and a faint highlight.

## Changes in 2.9

- "Code" always shows: grey when you don't hold this zone's Code, green when you do.
- `//lim cards off` / `//lim code off` hide the card squares / the Code marker (both on by default,
  saved per character); `on` brings them back.

## Changes in 2.8

- Floor cards: a square per card on each sector's row, filled green as it lands in the Temporary
  bag (Temenos N/W/E 1-4, C 1-3; Apollyon NW/NE 1-5, SW/SE 1-4).
- A gold "Code" while you hold the zone's Temenos / Apollyon Code.
- The text overlay shows cards as `##--` after each chest, and the Code on its own line.

## Changes in 2.7

- The "Opened n/4" row and the line under it are gone too: the chest rows start at the top of
  the window, which is a row shorter.

## Changes in 2.6

- The gauge beside "Opened n/4" is gone: the rows below already show which chests are open.
  The window keeps its size.

## Changes in 2.5

- `//lim lock` / `//lim unlock`: stop the window being dragged, or allow it again (saved per character).
  Nexus's panel has Lock / Unlock for it.

## Changes in 2.4

- The short command is `//lim` (was `//ll`): LightLuggage uses `//ll` too, and Windower sent it
  there. `//limbusledger` still works.

## Changes in 2.3

- Works with Nexus (`nexus_client.lua`, new file): it knows where the window is and draws it above or
  below the other nui windows.

## Changes in 2.2

- Window settings per character: position, scale, text or window, and the text overlay's font
  and size. Re-applied when you log in on another character. (Chest progress, run history and
  stats were already per character.)

## Changes in 2.1

- Renamed **LimbusLedger**: folder `addons/LimbusLedger`, commands `//ll` and `//limbusledger`,
  DLL `libs/_limbusledger.dll`, chat lines start with `[LimbusLedger]`, an author line on load
- The first load copies LimbusHelper's settings, saved chests and run history

## Changes in 2.0

- Drawn with nui as one of the game's own windows: frame in your window style, the game's fonts,
  a gauge for chests opened, a fixed even size, the zone's name on the frame
- Dragging the window is saved; clicks on it don't reach the game; `//ll scale`
- Hides while zoning and in cutscenes
- `//ll ui` shows how it's drawn and nui's status; `//ll ui text` / `nui` switches
- The text overlay stays as the fallback; `//ll hide` now really hides (it used to come back
  within half a second inside Limbus)

## Changes in 1.12

- Overlay uses Consolas (fixed width) so the columns and distances line up; `//ll font`
- `//ll undo` takes the last run out of history and back onto the overlay to fix it
- `//ll history` shows at most 20 runs
- The overlay only redraws when its text changes

## Changes in 1.11

- `//ll stats <name>` / `//ll history <name>` for any character with logged runs
- `//ll stats all`: a line per character (runs, bonuses, average chests to the bonus, units per
  run), then combined totals; `//ll history all` lists every character's runs together

## Changes from 1.06

- Distance check runs before the duplicate-line cooldown, so a ??? can't block a real chest
- `//ll sector <sector> 5000` logs a bonus
- Bonus results and opening order are saved and survive a reload
- Gold colour for bonus chests; orange "Bonus?" for the likely last chest
- Live distances and nearest-chest marker
- Auto-reset cancelled on zoning out or manual reset; `//ll reset <zone>` works outside Limbus
- Dragged position saved; `//ll pos x y` and `//ll size n`
- Debug output goes to a file instead of chat
- Run history with `//ll stats` and `//ll history`

## Credits

- Author: Valdimar @ Phoenix.
- Original addon (LimbusHelper 1.06): Kaius @ Bahamut ([djlabbe/LimbusHelper](https://github.com/djlabbe/LimbusHelper)).
- Drawing: [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see
  `plugin/NUI-LICENSE`). The art it draws is read from your own game install; none of it ships
  with the addon.
