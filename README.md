# Questie: Sirus Edition

WoW Sirus adaptation of [Questie](https://github.com/Questie/Questie), based on [widxwer's 3.3.5a backport](https://github.com/widxwer/Questie), maintained by [Darskiy](https://github.com/Darskiy/Questie-Sirus).

## Sirus Compatibility & Features

- **Dragonflight UI Support**: Seamless integration with Sirus's backported `ObjectiveTrackerFrame`, `QuestObjectiveTracker`, and legacy watch frames.
- **Strict Chat Link Validation**: Native `GetQuestLinkByID` integration and server-compliant quest links (`ChatStrictLinkChecking >= 1`) that never drop in chat.
- **Custom Nameplates**: Zero-allocation FontString resolution across ElvUI, Kui_Nameplates, TidyPlates, Aloft, and stock Blizzard nameplates.
- **Custom, Allied & Renegade Factions**: Full 32-bit bitmask support for all 28 Sirus playable races (up to `2^27`, including Skyborne), dynamic `UNIT_FACTION` / `C_FactionManager` updates without `/reload`, configurable Renegade quest visibility, neutral starters, and displaced NPC races (IDs 43–52).
- **Custom Zones & Maps**: Empirically verified `WorldMapArea.dbc` projections and bounds for Tol'Garod (surface & prison), Gilneas, Lost Island, Rising Depths, Mangrove Island, Tel'Abim, Norderon, Exile's Reach, Andrakkis, Zephras Isle, and Forbes Island.
- **Quest Completion Protocol**: Native Sirus `QUEST_COMPLETED` / `QUEST_COMPLETED_BUCKET_UPDATE` custom events, `IsQuestCompleted()` hook, dynamic fallback objectives, and multi-phase quest enders.
- **Engine Runtime Hardening & Party Sync**: 1D fast-path byte stream deserialization (fixes party quest sync loss), safe 24-hour cyclic clock wrap preventing clock desync crashes, non-invasive `DevTools_Dump` polyfill, unified throttled logging engine, and localized dungeon/battleground zone resolution.

## Installation

1. Download or clone this repository.
2. Copy the `Questie-Sirus` folder into your World of Warcraft AddOns directory:
   ```text
   World of Warcraft Sirus/Interface/AddOns/Questie-Sirus/
   ```
3. Restart the game client or run `/reload` in game.

## Updates

Once installed, the **Sirus Launcher** automatically recognizes Questie-Sirus in the **Addons** tab and manages future updates directly from this repository via its built-in GitHub updater.

## Commands

- `/questie` — Open the configuration menu.
- `/questie journey` — Open the Journey log and database search.
