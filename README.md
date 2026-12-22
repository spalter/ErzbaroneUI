# ErzbaroneUI

A reduced World of Warcraft Forever Interface

## Usage

Extract the `ErzbaroneUI` directory from the release zip into the `World of Warcraft\_forever_\Interface\AddOns\` directory.
To open the configuration, select ErzbaroneUI in the minimap's AddOns menu, go to Game Menu → Options → AddOns → ErzbaroneUI or type `/eui`.
Scroll the settings panel with the mouse wheel or scrollbar to reach all options.

### Via CurseForge

The addon is available on CurseForge too, search for `ErzbaroneUI` or [on their website](https://www.curseforge.com/wow/addons/erzbaroneui).

## Features

- Auto sell grey items
- Auto repair
- Optional vignette effect
- HDR options
- Five second rule timer on the player mana bar
- Optional swing timer spark on the player power bar for melee and ranged fighters
- Textured health and power bars on the unit frames (classic, smooth, skills or a custom `textures\statusbar` file), also selectable for the cast bars
- Class colored health bars for players and grey health bars for creatures tapped by others
- Optional compact remaining-health numbers on enemy nameplates: off (default), always, or while the player is in combat (including nearby enemies not being fought)
- Optionally hides the large threat glow around the player, target and focus frames
- Cast count on action buttons (how often a mana spell can be cast with the current mana; capped at 127 while mana is protected by the client)
- Red tint on action buttons while the target is out of range
- Hides the button column left of the chat window
- Hides the chat tabs until the mouse is over the chat window
- Hides the vertical action bars on the right until hovered
- Emote selection beside the mouse cursor, with 36 emotes
- Improved Main Actionbar Layout
- Optional **Zen Mode** (disabled by default): auto-hides the improved layout's three bottom actionbars, stance/shapeshift and pet bars, tracking bars (including XP, reputation and battleground honor), gryphons and the early-landing button during taxi flights, plus the standalone minimalist quest tracker. Each area reveals independently when hovered, including in combat. The landing button joins the bars' hover area and retains its native click action; regular vehicle-exit controls stay unchanged. Blizzard's tracking-bar transitions remain independent of the fade. Edit Mode keeps both areas visible; dragging actions and hovering spell flyouts keep the bars visible. Right-click your player portrait and use **ErzbaroneUI: Zen Mode** to switch both immediately, including in combat. Only affects improvements you have enabled; it does not enable them or change Blizzard's tracker, right-side fading or minimap fading. The shortcut appears when either improvement is enabled. Your previous bottom-bar autohide preference is carried over.
- Prevents automatic action-bar spell placement when switching specs or learning spells (enabled by default)
- Micro menu position presets
- Hides the bag names in the bag windows
- Compact minimap with optional mouseover fading for its buttons, clock and player coordinates (when enabled); pending calendar invites remain visible.
- Optional world map hover labels with zone and fishing levels (disabled by default)
- Optional standalone minimalist quest tracker (disabled by default): watched normal and campaign quests in one compact list, with no global/category headers or reserved header spacing. Uses addon-owned frames with muted warm grey text, outlined titles and hover highlighting, following Blizzard's tracker position. Shows quest objective text and ready/complete/failed states; scroll over long lists. Left-click anywhere in an entry to open its world map quest-log details; Shift-left-click to stop tracking it. Hides Blizzard's tracker through its secure visibility driver and an addon-owned secure child-frame show guard without rewriting native blocks or layout bookkeeping. This first version does not show world quests, scenarios, battleground objectives, achievements, timers, progress bars, special widgets, quest offers or quest-item buttons. Use bags/actionbars for quest items where available, and **manually disable the option when you need Blizzard's full tracker**; there is no automatic fallback. Setting changes wait until combat ends. Reload once when upgrading from the previous native-tracker skin to remove its old hooks.

## Development

From the addon directory, run all Lua tests with `lua tests\run_test.lua`.
The runner discovers `*_test.lua` files (excluding itself) and runs each in a separate process; it requires PowerShell.
Visual appearance and actual combat protection still need testing in the Forever client.

## Screenshots

![ErzbaroneUI (UI)](docs/full.jpg)
![ErzbaroneUI (UI)](docs/settings.jpg)
![ErzbaroneUI (UI)](docs/actionbars.jpg)

## Credits

- [FiveSecondRule](https://github.com/smp4903/FiveSecondRule) and [WeaponSwingTimer](https://github.com/LeftHandedGlove/WeaponSwingTimerAddon) for the idea of the timer sparks on the power bar
- [wow-ui-source](https://github.com/Gethe/wow-ui-source) by Gethe, the Blizzard interface source used as reference
- [wow-ui-source-forever](https://github.com/Ketho/wow-ui-source-forever/tree/forever) by Ketho, the matching Forever FrameXML reference (upstream live sources differ)
- [Warcraft Wiki](https://warcraft.wiki.gg/wiki/World_of_Warcraft_API) for the API documentation
- [World of Warcraft Programming](https://wowprogramming.com/index.html)
