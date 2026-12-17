# Icons

Placeholder icons drawn as simple SVGs so the UI's icon slots are filled and working. To swap one
in, replace the file with the real icon under the same name (PNG or SVG; for PNG, also update the
path in the resource below), then run `godot --headless --import`.

| File | Used by |
| --- | --- |
| `arcane_bolt.svg`, `fireball.svg`, `frost_nova.svg`, `blink.svg`, `force_wave.svg` | `icon` in `data/abilities/<id>.tres`: the spell buttons, and upgrade cards for that spell |
| `end_turn.svg`, `cancel.svg`, `speed.svg` | `data/ui/icons.tres` (`UiIcons`): the HUD buttons |
| `burning.svg`, `chilled.svg`, `taunted.svg`, `rooted.svg`, `stunned.svg` | `statuses` in `data/ui/icons.tres`: drawn under each unit's health bar |
| `lethal.svg` | Preloaded by `scenes/battle/health_bar.gd`: the skull over a unit an aimed spell would kill |
| `passive.svg` | `passive` in `data/ui/icons.tres`: upgrade cards for upgrades that change no spell |
| `arcane_bolt.svg` (again) | the title screen's emblem (`Emblem` in `scenes/title/title.tscn`); point it at a logo when there is one |

Unit portraits are not here: `art/portraits/<unit id>.png` are rendered from each unit's 3D
figure by `tools/make_portraits.gd` (run `godot -s tools/make_portraits.gd`, without
`--headless`). They fill `portrait` on each `UnitDef` for the turn-order strip; a unit without
one shows its initial.

Other slots, empty for now (the UI falls back to text):

- `icon` on each `UpgradeDef` (`data/upgrades/*.tres`). Without one, an upgrade card shows its
  spell's icon, and passives show none.
- Hero wind-ups (`aimed_shot`, `charge`, `prayer`) and hero abilities: nothing shows hero ability
  icons yet.

Icons are drawn at about 40–70 px on a phone. Square art with a transparent background and a
bold silhouette reads best. Coloured icons are fine: buttons do not tint them.

## Styling

Colours, button shapes and text styles live in one theme, `data/ui/game_theme.tres` (open it in
Godot's theme editor). Variations: `AccentButton` (End turn, Tap to start), `ArmedButton` (the
selected spell), `HeaderLabel`, `MutedLabel`, `TitleLabel` and `HintPanel`. To use a custom
font, set the theme's default font there.
