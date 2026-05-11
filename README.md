# GearScoreLite 3x05

A lightweight World of Warcraft 3.3.5 (WotLK) addon that calculates and displays gear scores for players and items.

**Author:** xLT69x  
**Original Author:** Mirrikat45  
**Version:** 3x05  
**Interface:** 3.3.5 (30300)

---

## Installation

1. Download and extract `GearScoreLite_3x05.zip`.
2. Copy the `GearScoreLite_3x05` folder into your WoW addons directory:
   ```
   World of Warcraft/Interface/AddOns/GearScoreLite
   ```
3. Launch WoW and enable **GearScoreLite** on the character selection screen.

---

## What It Does

- Shows a **GearScore** when you hover over another player.
- Shows a **GearScore** when you hover over an equippable item.
- Displays your own GearScore on your **Character (PaperDoll)** frame.
- Optionally shows the **average item level** alongside scores.
- Optionally shows a **comparison** between your score and the hovered player's score.
- Reduces scores for **un-enchanted** enchantable slots.
- Applies correct **Hunter** weapon weightings for ranged and melee slots.
- Handles **Titan Grip** (Warrior two-hander in main hand with offhand equipped).

---

## Slash Commands

Type `/gs` or `/gearscore` in chat for a list of options.

| Command | Effect |
|---|---|
| `/gs player` | Toggle GearScore display on players |
| `/gs item` | Toggle GearScore display on items |
| `/gs level` | Toggle item level display |
| `/gs compare` | Toggle score comparison vs. your own |
| `/gs detail` | Toggle per-slot item score breakdown |
| `/gs reset` | Reset all settings to defaults |
| `/gs help` | Show the full options list |

---

## GearScore Color Tiers

| Color | Range | Label |
|---|---|---|
| Gray | 0 – 1000 | Trash |
| White | 1001 – 2000 | Common |
| Green | 2001 – 3000 | Uncommon |
| Blue | 3001 – 4000 | Superior |
| Purple | 4001 – 5000 | Epic |
| Orange | 5001 – 5999 | Legendary |

---

## Change Log

### 3x05
- Fixed division by zero crash when a target has no loaded items.
- Fixed `GS_ItemLinkTable` being reset on every loop iteration (broke the detail view — only the last slot ever showed).
- Fixed nil check order in `GearScore_GetQuality` (nil was used before being checked, causing errors on edge cases).
- Fixed `GearScore_GetEnchantInfo` crashing when given an unexpected item link pattern.
- Fixed `TempScore` and `ItemLink` leaking into global scope inside `GearScore_GetScore`.
- Fixed `ItemName`/`ItemLink` leaking into global scope in all tooltip hook functions.
- Removed always-false `PVPScale == 0.75` dead code branch (PVPScore was always 0).
- Implemented `/gs reset` command — it was listed in the help text but never handled.
- Added `/gs detail` command to toggle per-slot item score detail (setting existed in code but had no default value and no command).
- Added `Detail` key to `GS_DefaultSettings` so the setting initializes correctly.
- Fixed `.toc` title missing `|` before the second color code (showed raw hex prefix as plain text).
- Removed duplicate keys in `GS_Special` that silently overwrote earlier entries (`Dalha`, `Greatmelinko`, `Midiga`, `Halcyana`, `Deaddolly`).
- Fixed trailing space in `["Drgoodhead "]` key (would never match any player lookup).
- Fixed realm name typo `"Bruning Legion"` → `"Burning Legion"` for `Droodzz`.

### 3x04
- Fixed an error with GS scores over 6000.
- GS is now reduced on un-enchanted items that are enchantable.

---

## Notes

- Gem sockets are not detectable via the WoW API on initial inspection — gem penalties cannot be applied.
- GearScore is an approximation based on item level and slot weighting. It does not account for stat distribution or spec suitability.
- Settings are saved per account via `SavedVariables` and persist across sessions.
