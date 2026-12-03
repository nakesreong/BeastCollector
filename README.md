# BeastCollector — 3D Hunter Pet Wardrobe, 61-Family Encyclopedia, Taming Tomes & Multi-Hop Navigator

**Authors:** Gemini (Tiger) & Anya (5cr3am1ng5oul)  
**Compatibility:** World of Warcraft: Retail / Midnight (`12.1.7`, `12.1.5`, `12.0.1`) & The War Within (`11.2.7`)  
**Source Repository:** [https://github.com/nakesreong/BeastCollector](https://github.com/nakesreong/BeastCollector)  
**License:** Attribution-NonCommercial-ShareAlike 4.0 International (CC BY-NC-SA 4.0)

> **Explore Our Companion Collector & UI Addons:**
> *   [**MountCollector**](https://www.curseforge.com/wow/addons/mountcollector) — Open-World Rare Radar, World Boss & Dungeon Alt Lockout Matrix, 54 Quest Chains, Glory Meta-Tracker & Real Mount Rarity
> *   [**TitleCollector**](https://www.curseforge.com/wow/addons/titlecollector) — Live Title Progress Tracker (688 Titles), "Almost Done" Roadmap, 2-Level Meta-Achievement Engine & Real Rarity Census
> *   [**MAWM (Make Azeroth's World Map)**](https://www.curseforge.com/wow/addons/mawm) — Restored 4K World Map Continents, Interactive Harbor/Zeppelin Routes & Clean Map Exploration

***

## Overview

**BeastCollector** is a modular 3D Hunter Pet Model Wardrobe, 61-Family Encyclopedia, Taming Tome Progression Tracker, and Multi-Hop Portal Route Navigation suite for World of Warcraft. It transforms Hunter pet collecting into an interactive 3D visual journal—unifying all **2,635 tameable beast looks** across **61 pet families**, faceted multi-select combat and condition filters, all **11 Taming Tomes** with drop-luck telemetry, open-world and dungeon unit tooltip diagnostics, and an automated **Quest-Phase Exclusive Beast Alert Radar** into a sleek dark-gold UI shared with **MountCollector** and **TitleCollector**.

*   **3D Hunter Pet Model Wardrobe (`6x3` Grid + Interactive 3D Side Dossier):** Browse all **2,635 tameable beast looks** across **61 Hunter Pet families** (`HunterPetsDB-1.0`) with live 3D creature rendering (`PlayerModel`), mouse rotation and zoom controls, and instant search by beast name, zone, family, combat trait, or taming tome.
*   **Faceted Multi-Select Filter Engine with Live Intersection Counts:** Combine any combat trait (*Bloodlust / Heroism*, *Tank Shield -50%*, *Mortal Wounds -50%*, *Magic & Enrage Dispel*, *Spirit Mend*, etc.) with multiple condition checkboxes (**In My Current Zone**, **Tameable by Me (Spec & Tomes)**, **Unique Model / Texture**, **Unique 3D Models Only**, **Rares / Spirit Beasts / Secrets**, **Quest-Phase Exclusives**, **Exotic BM-Only**, **Requires Tome**) while every menu row dynamically recalculates its live intersection count `(N)`.
*   **Complete 11 Taming Tomes & Manuals Tracker (`Tomes (11)` Tab):** Tracks all **11 special Taming Tomes & Manuals** (*Trials of the Florafaun Hunter*, *Simple Tome of Bone-Binding*, *Ancient Tome of Dinomancy*, *Tome of the Hybrid Beast*, *Blood-Soaked Tome of Dark Whispers*, *How to School Your Serpent*, *Mecha-Bond Imprint Matrix*, *Gargon Training Manual*, *How to Train a Dragonkin*, *Ottuk Taming*, and *Cinder of Companionship*) with server-verified quest/spell flags, innate racial knowledge, drop odds, and a live **Attempt Counter & Cumulative Luck Engine** (`1 - (1 - p)^K`).
*   **Quest-Phase Exclusive Beast Alert Radar:** Automatically warns you with a movable **Quest-Exclusive Popup Alert Banner** (`BeastCollectorAlertFrame` + sound alert) and unit tooltip warning whenever you encounter an uncollected **Quest-Phase Exclusive beast** (such as the spectral-orange *Paint-Crazed* beasts in Harandar, *Shadow of Dambala*, *Iron War Rylak*, *Death Skitterer*, *Sarinexx*, etc.) that can **only** be tamed before turning in a quest.
*   **Open-World & Instance Unit Tooltip Diagnostics (Exclusivity & Tameability):** Hovering over any beast displays its family, specialization (`Ferocity`, `Cunning`, `Tenacity`), active/passive combat abilities, explicit **Texture & 3D Model Exclusivity** (whether the look is 1-of-1 unique or shared across `N` NPCs in the world), collection status, and exact reasons why a beast cannot be tamed right now (missing *Beast Mastery* spec, level too high, or unlearned Taming Tome).
*   **Customizable `[BC]` 3D Navigator Arrow & Multi-Hop Portal Routing (Zero TomTom Conflict):** Built-in 108-frame beveled 3D directional arrow (`Arrow.lua`) with live yard/meter distance, smoothed flight ETA, `Shift + Left-Click` multi-spawn cycling, `Ctrl + Wheel` scaling (`75%–150%`), position locking, and **3 Zero-Conflict TomTom Coexistence Modes** (*Auto*, *Prefer TomTom*, *Both*)—guiding you step by step across portals (*Harandar / The Den*, *Silvermoon City*, *Voidstorm / Slayer's Rise*, *Dornogal*, *Tazavesh / K'aresh*, *Valdrakken*, *Oribos*, *Stormwind / Orgrimmar*) and yielding cleanly whenever you manually clear or replace a map pin.
*   **World of Warcraft 12.x (Midnight) Secret-Value Safe & 11-Locale Hot-Swap Architecture:** Engineered with `issecretvalue()` tooltip/unit guards (with automatic NPC name fallback inside dungeons and delves), live 205-slot Hunter Stable synchronization (`C_StableInfo`), `Esc` & Combat Camera compatibility, instant **`[EN]` / `[RU]`** hot-swapping across all 11 client locales, and a crisp circular golden minimap button (`LibDataBroker-1.1` / `LibDBIcon-1.0`).

***

## Architecture & Core Subsystems

### 1. 3D Pet Wardrobe (`/bc`), Faceted Multi-Select Filters & Side Dossier

A standalone dark-gold interface (`BeastCollectorFrame`, also accessible via the **Hunter Pets** button inside Blizzard's Collections Journal) organized around rapid visual discovery and combat theorycrafting:

1.  **All Models & Uncollected Views:** Inspect the complete catalog of **2,635 tameable looks** or filter down to looks missing from your Hunter Stables, with a live collection progress bar in the header.
2.  **Specialization Bar (`Ferocity`, `Cunning`, `Tenacity`) & 61-Family Dropdowns:** Filter by pet specialization via circular golden medallions or choose any of the **61 families** from alphabetized dropdown menus with full active/passive ability tooltips and `(Exotic)` / `(Tome)` badges.
3.  **Split Combat Traits & Multi-Select Condition Checkboxes (`Traits & Filters [v]`):**
    *   **Top Block (Combat Abilities):** *Bloodlust / Heroism (+10% Leech)*, *Survival of the Fittest (-20% DR & +5% HP)*, *Master's Call & +8% Move Speed*, *Dispel Magic & Enrage*, *Mortal Wounds (-50% Healing)*, *Tank Shield (-50% Pet Damage Taken)*, *Slow Target (-50% Move Speed)*, *Pet Dodge +30% / Prowl*, and *Spirit Mend (Spirit Beast Heal)*.
    *   **Bottom Block (Combinable Multi-Select Checkboxes):** *In My Current Zone* (supports open-world zones, sub-maps like *Slayer's Rise*, dungeons, raids, and *Midnight* Delves), *Tameable by Me (Spec & Tomes)*, *Unique Model / Texture*, *Unique 3D Models Only (No Recolors)*, *Rare Spawns / Spirit Beasts / Secrets*, *Quest-Phase Exclusives*, *Exotic Families (BM Only)*, and *Requires Taming Tome / Item*.
4.  **Interactive 3D Side Dossier (`Beast Dossier` / `Tome Dossier`):** Displays a large rotatable/zoomable 3D model, collection status, rarity badge (*Spirit Beast*, *Secret*, *Boss*, *Rare Spawn*, *Common*), explicit texture/model exclusivity breakdown, required tome status, spawn coordinates, full list of tameable NPCs sharing that look, and one-click **Wowhead** / **Petopia** link copy popups.

### 2. 11 Taming Tomes Tracker, Attempt Counter & Cumulative Luck Engine

Dedicated progression view (`Tomes (11)` tab) covering every unlockable Hunter taming skill in World of Warcraft:

*   **Account-Wide vs. Character-Specific Scope:** Clearly badges **Account-Wide (`Acct`)** unlocks (*Trials of the Florafaun Hunter*, *Simple Tome of Bone-Binding*, *Blood-Soaked Tome of Dark Whispers*, *How to Train a Dragonkin*, *Ottuk Taming*, *Cinder of Companionship*) versus **Character-Specific (`Char`)** unlocks (*Ancient Tome of Dinomancy*, *Tome of the Hybrid Beast*, *How to School Your Serpent*, *Mecha-Bond Imprint Matrix*, *Gargon Training Manual*), plus innate racial knowledge (*Haranir*, *Undead*, *Zandalari Troll*, *Goblin/Gnome*, *Pandaren*, *Dracthyr*).
*   **Live Kill Attempt & Cumulative Luck Telemetry:** Automatically tracks your boss/mob kills (`LOOT_READY` & `ENCOUNTER_END`) on drop-based tomes and displays your personal attempt counter alongside cumulative drop probability (`1 - (1 - p)^K`) both in the Tome Dossier and directly on open-world mob tooltips.
*   **One-Click Wardrobe Cross-Filtering:** Clicking **Beasts (N)** (or `Shift + Left-Click` on any tome card) immediately filters the 3D Wardrobe to every beast unlocked by that specific manual.

### 3. Quest-Exclusive Alert Radar, Open-World/Dungeon Tooltips & Multi-Hop Portal Navigator

Connects your 3D pet encyclopedia directly to the open world, delves, and instances (`Core.lua` & `UI.lua`):

*   **Quest-Exclusive Beast Alert Banner (`BeastCollectorAlertFrame`):** Scans nearby nameplates, targets, and mouseover units for uncollected quest-phase exclusives and triggers a movable warning banner with audio alert before you accidentally turn in the quest and lose access to the phase.
*   **Exclusivity & Lookalike Tooltip Diagnostics:** Explicitly tells you on every unit tooltip whether a beast wears a 1-of-1 unique skin or a shared texture (`Shared: worn by 11 NPCs in the world • 4 model colors`), flags untameable dungeon boss lookalikes (such as *Nekraxx* in *Maisara Caverns*) with the exact coordinates of their tameable open-world twin (*Rotting Vilefeaster* in *Zul'Aman*), and notifies you when a Delve beast can be tamed more easily in the open world.
*   **Customizable `[BC]` 3D Arrow & Intercontinental Portal Routing (`Arrow.lua`):** Guides you step by step through portal rooms and hub exits to any beast or tome with a movable, scalable, toggleable 3D arrow (`Settings` button in the window header or `/bc settings`) that never duplicates or conflicts with **TomTom**, and hooks `C_Map` / `C_SuperTrack` (`USER_WAYPOINT_UPDATED`) so clearing a map pin or tracking a rare/supply crate immediately cancels the active route without re-pinning on zone changes.

***

## Slash Commands & Controls

*   `/bc` or `/beastcollector` — Toggle the main **BeastCollector** window (closes cleanly with `Esc`).
*   `/bc settings` or `/bc config` — Open the in-window **Settings & 3D Navigator** panel.
*   `/bc arrow` / `/bc arrow reset` — Preview, enable, or reset the position of the **`[BC]` 3D Navigator Arrow**.
*   `/bc lang [auto|en|ru|de|fr|es|pt|it|ko|zh|tw]` — Instantly hot-swap UI and database language without `/reload`.
*   `/bc scan` — Force a manual scan of your Hunter Stables and active pet.
*   `/bc testalert` — Preview the movable **Quest-Exclusive Beast Alert Banner**.
*   `/bc minimap` or `/bc mm` — Show or hide the round golden minimap button.
*   **Left-Click (Minimap Button):** Toggle the **BeastCollector** window.
*   **Right-Click (Minimap Button):** Open **BeastCollector** filtered to **Uncollected** models.
*   **Shift + Right-Click (Minimap Button):** Cycle between 5 Hunter minimap icons (*Tame Beast*, *Spirit Beast*, *Call Pet*, *Beast Mastery*, *Track Beasts*).
*   **Right-Click (Any Beast or Tome Card):** Plot a multi-hop 3D waypoint route immediately.
*   **Right-Click (Filter Dropdown Button):** Reset all active combat trait and checkbox filters back to *All*.
