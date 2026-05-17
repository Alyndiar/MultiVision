# MultiVision (OpenMW Lua)

MultiVision adds four vision modes with three configurable usage methods:

- Spells (per mode)
- Enchanted rings (per mode + master ring)
- Hotkeys (activate + cycle)

## Included Vision Modes

- Night Vision
- Thermal Vision
- X-Ray Vision
- Arcane Vision

## Default Hotkeys

- Activate / toggle: `N`
- Cycle mode: `.`

Both can be changed in `Settings -> MultiVision`.

## Distribution In World

This build uses a global distributor script:

- Rare spell vendors can learn and sell the vision spells.
- Rare magic merchants can stock the vision rings.
- Rare containers can receive ring drops and lore fragments.
- The master ring is unique and placed once in a fixed location set:
  - `Tel Fyr, Hall of Fyr` (primary)
  - fallbacks: `Tel Fyr, Onyx Hall`, `Tel Fyr, Corprusarium`

## Merchant / Loot Notes

OpenMW Lua currently does not expose mutable **item leveled list records** in `openmw.content`.
Because of that, this mod uses a leveled-like runtime injection approach (`onActorActive` / `onObjectActive`) instead of direct leveled-list patching.

## Reference Note

HUDMarkers was used as a behavioral reference during overlay debugging/testing.
MultiVision does not copy HUDMarkers code or assets; it uses its own overlay rendering, detection logic, and textures.

## Settings Behavior

Per spell/ring mode, you can configure:

- enabled/disabled
- direct grant to player
- world distribution toggle (merchant stock)
- economy reference value
- ring charge
- spell base magicka cost (implemented as extra magicka drain on cast)

For the master ring:

- enable/disable master ring
- direct grant
- unique world placement toggle
- base value + charge

## Scripts

- `LOAD`: creates MultiVision magic effects, spells, enchantments, lore books.
- `MENU`: registers settings and key bindings.
- `GLOBAL`: creates ring records, distributes spells/rings/loot, places master ring.
- `PLAYER`: handles hotkeys, shader, mode logic, grants, and custom magicka drain.

## Install

1. Add this folder to OpenMW data paths.
2. Enable `MultiVision.omwscripts`.
3. Start the game and open `Settings -> MultiVision`.
