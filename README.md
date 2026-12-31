# LimbusLedger

Tracks the four treasure chests in Apollyon and Temenos and shows which one gave the bonus units
(5,000 instead of 3,000), with a ledger of every run: stats per character, history, and undo for a
wrong result. Drawn with [nui](https://github.com/jintawk/nui) as one of the game's own windows
(the same library PREMAforge uses), with the plain text overlay as a fallback.

**Author:** Valdimar @ Phoenix  **Version:** 3.7  **Commands:** `//lim`, `//limbusledger`

Started as Kaius @ Bahamut's LimbusHelper 1.06 ([djlabbe/LimbusHelper](https://github.com/djlabbe/LimbusHelper))
and was called LimbusHelper up to 2.0. On GitHub: [Valdimar/LimbusLedger](https://github.com/Valdimar/LimbusLedger).

## Update check

A few seconds after you log in, LimbusLedger checks GitHub once and always says in chat how it
went:

- **Up to date:** `[LimbusLedger] Up to date (version 3.7).`
- **Update available**, in a different colour so it stands out:
  `[LimbusLedger] UPDATE AVAILABLE: version X.Y is out (you have 3.7). Get it from github.com/Valdimar/LimbusLedger`
- **Newer than GitHub** (an update that hasn't been released yet).
- **Couldn't check** (no HTTPS support, or GitHub didn't answer).

The game can pause for a moment while it checks (at most 3 seconds, usually much less). Reload the
addon to check again.

## Install

1. Unzip `LimbusLedger-v<version>.zip` into `Windower4/addons/`. You get `addons/LimbusLedger/`.
   Or from GitHub: download the repo (Code > Download ZIP). It unzips to a folder named
   `LimbusLedger-main`; rename it to `LimbusLedger` and put it in `Windower4/addons/`.
2. **The DLL comes with it:** `libs/_limbusledger.dll` from this repo is built and ready to use.
   You only need to build it yourself if you change `plugin/` (see Building the DLL). LimbusHelper's
   or PREMAforge's DLL won't work here: the name is part of the DLL.
3. In game: `//lua unload limbushelper` if it's running, then `//lua load LimbusLedger`. To load
   it every time, change `lua load limbushelper` to `lua load LimbusLedger` in
   `Windower4/scripts/init.txt`.

**Coming from LimbusHelper:** the first time it loads, LimbusLedger copies your settings, saved
chests and run history from `addons/LimbusHelper/data/` (chat says how many files). The old files
aren't changed; once it has them you can delete the `LimbusHelper` folder. Load only one of the two.

**Updating:** unzip over the old copy and `//lua r limbusledger`. Your data in `data/` is kept.
If an update brings a new `libs/_limbusledger.dll`, `//lua unload limbusledger` before copying it
in: the game locks a loaded DLL, so the copy fails while the addon is running.
Rebuild the DLL only when `plugin/` changes: the DLL keeps its own number (2.1, in
`plugin/LimbusLedgerModule.cpp`), and it hasn't changed since 2.1.

## Building the DLL

Optional: the repo already has a built `libs/_limbusledger.dll`. Build it yourself only if you
change `plugin/` or would rather not use a prebuilt file.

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

It prints `built libs/_limbusledger.dll` (about 730 KB).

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
  | Orange **Bonus?** | the last unopened chest after three standard ones (a guess: the game doesn't always give a bonus in four) |

  `>` and a faint highlight mark the chest nearest to you.
- **Floor cards:** each row has a square per floor card of that sector (the Temporary items you
  get for clearing a floor), filled green as the card lands in your Temporary bag. Temenos: N, W
  and E F1-7, C F1-4 (25 in all). Apollyon: NW 1-5, SW 1-4, NE 1-5, SE 1-4 (18). The game wants
  every card of the zone before any chest opens. Cards are Temporary items, so the squares empty
  when you leave the zone, or when a chest takes them. Once every card of a sector
  is in, that sector's name turns green. Shown by default; `//lim cards off` hides them (and the
  window gets narrower). `//lim cards list` prints what your Temporary bag holds, by sector.
- **Bottom line:** what's next: `Open a chest to start`, `2 chests left`,
  `NE is the bonus?`, `Bonus! Resets in 5s`, `No bonus, resets 5s`. **Code** at its right end is
  this zone's Temenos / Apollyon Code (a Temporary item): **green** while you hold one, **grey**
  when you don't. In the both-zones view it's on each zone's name line, lined up with the card squares. Shown by default;
  `//lim code off` hides it.

The window is the same size whatever it shows, so nothing jumps around as chests open. After a
bonus, tracking resets 5 seconds later. So does a run where all four chests gave the standard
3,000: it goes into your history as "no bonus" and you start over. If you leave the zone or reset
by hand before then, the countdown is cancelled.

- **Drag it** by holding the left mouse button anywhere on it. The spot is saved (separately from
  the text overlay's). Clicks on the window don't reach the game.
- **Size:** drawn at the game's UI scale by default, so on a 4K screen with a 1920-wide UI it's
  twice as big, like the game's own windows. `//lim scale one` draws 1:1 screen pixels, or give a
  number (`//lim scale 1.5`).
- **Window style:** follows the one you pick in the game's config menu.
- **Hides** while you zone (from leaving until the next zone loads). In Apollyon and Temenos it
  stays up during events, so it's there while the Limbus menus are open; elsewhere (`//lim show`)
  it hides during cutscenes.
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
| `//lim cards list` | What your Temporary bag holds right now: each sector's floors, the Code, and every item id (handy to check the squares against the game) |
| `//lim code [on\|off]` | The Code marker (on by default; alone, flips it). Per character |
| `//lim ui [text\|nui]` | How it's drawn now and nui's status / switch (reloads) |
| `//lim size <n>` / `//lim font <name>` | Text overlay only: font size (6-40) / font (keep it fixed-width) |
| `//lim debug` | Toggle logging every incoming chat line to `data/debug_<date>.log`, and every change to your Temporary bag (cards and Codes) |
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

## Credits

- Author: Valdimar @ Phoenix.
- Original addon (LimbusHelper 1.06): Kaius @ Bahamut ([djlabbe/LimbusHelper](https://github.com/djlabbe/LimbusHelper)).
- Drawing: [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see
  `plugin/NUI-LICENSE`). The art it draws is read from your own game install; none of it ships
  with the addon.
