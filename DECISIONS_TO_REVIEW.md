# Decisions to review

You asked me to make the calls that are normally yours and leave TODOs to double-check. Each item
says what I decided, why, where it lives and how to undo it. In code, the same spots carry a
`TODO(review)` comment (`grep -rn "TODO(review)" scripts scenes`). Tick items off or delete them
as you go.

## Rules

- [ ] **A line of sight that grazes a pillar's edge counts as clear.** From the throne, the lines
  to (3, 8) and (5, 8) run exactly along the edge of the middle pillar. The old rule settled such
  ties by walk direction, so the left one was in sight and its mirror image was not. Now sight is
  clear if either way of stepping past the edge is, so mirrored positions always agree. The
  other fair choice was "blocked if either way is": fewer shots past pillars, for both sides.
  Where: `Grid.has_sight` in `scripts/core/grid.gd`. To flip it: `and` instead of `or`.

- [ ] **The boss opens every fight (your call); how the quicker heroes fit in (mine).** You asked
  for the boss to act first in round 1. I made round 1 start at the boss in the usual
  initiative order, so heroes quicker than the boss (the Ranger, initiative 14) take their first
  turn at the start of round 2: Archmage, Knight | Ranger, Archmage, Knight | ... Between any
  two boss turns every hero acts exactly once, as before. The alternative, moving the boss to
  the front of round 1 only (Archmage, Ranger, Knight | Ranger, Archmage, Knight), lets the
  Ranger act twice between the boss's first and second turns. Where: `BattleSetup.encounter`
  in `scripts/core/battle_setup.gd` (`turn_index`). To undo: delete that line.

- [ ] **Resolve anti-stall rule: adopted as the systems doc proposes.** From round 7 every hero
  hit deals +1 damage for each round past 6 (round 8: +2). Hero direct damage only: not burn,
  not the boss. A red "Resolve in N" chip appears on the turn strip from round 5, then
  "Resolve +N", plus a once-only hint. Why: the simulator had fights 5 and 6 running 10+ rounds
  (target 4 to 6). Where: `Combat.RESOLVE_ROUND` and `resolve_bonus` in `scripts/core/combat.gd`,
  applied in `scripts/core/effects.gd`, counter in `scenes/battle/turn_strip.gd`.
  To undo: set `RESOLVE_ROUND` very high.
- [ ] **One-turn immunity to control statuses: adopted.** When Stunned, Rooted or Taunted ends
  on a unit, it cannot receive that same status during its next turn. A blocked application
  emits `STATUS_RESISTED`, shown in the cast preview ("Boss resists Taunt") and on hero cards.
  Why: stops two Knights chain-taunting the boss and repeat Glacial stuns. Where:
  `Status.CONTROL`, `UnitState.immune`, `Turns.end_turn`, `Combat.apply_status`. To undo: empty
  `Status.CONTROL`.
- [ ] **Deep Reserves costs 10 max health** (and 10 carried health when taken), as the doc
  suggests. Watch its pick rate in run logs. Where: `data/upgrades/deep_reserves.tres`.
- [ ] **Wind-up numbers kept as built:** Aimed Shot, Charge and Prayer cost 2 AP, cooldown 2;
  Aimed Shot range 8 and 8 damage; Charge range 5, 6 damage plus Rooted 1; Prayer heals all
  allies 5. Force Wave (boss): 2 AP, cooldown 2, push 2, 3 damage if blocked. Why: no evidence
  yet to change them. Check the landed/declared numbers in real run logs against the target of
  about 1 in 3. Where: `data/abilities/*.tres`.
- [ ] **Heroes wind up more often** (AI only, no data changed). They used to declare only with
  exactly 2 AP left. Now they also declare in two more cases:
  - a hero with nothing to attack or heal from any tile it can reach walks into line and
    declares, instead of only walking;
  - a hero about to end its turn with AP to spare declares rather than wasting it.

  A declaration is valued at half its damage or healing (`HeroAI.WINDUP_DISCOUNT`), because it
  lands a round later and the boss can dodge.

  In the simulator (10 fights per party), declarations went from 29 to 44 and landed wind-ups
  from 12 to 24. The boss's win rates moved by 10 points at most in either direction, which is
  noise at that sample size.

  Not done: a hero with a target in reach still attacks rather than winding up. The AI scores
  one action at a time, so it cannot see that 4 AP buys two attacks; letting it prefer wind-ups
  there made Rangers give up two Shots for one Aimed Shot. Fixing that means planning whole
  turns. Where: `HeroAI.decide`, `HeroAI._windups_from`.
- [ ] **The three tuning questions are left as they are:** boss 6 AP, initiative order as in the
  unit data, 30% heal between fights. Let playtests decide. Change one knob at a time, boss AP
  first (the doc's order).
  Simulator results from 2026-12-11, for reference. 20 whole runs per variant, same seeds,
  random upgrade picks, AI on both sides. Nothing in data was changed.

  | Variant | Runs cleared | Boss health entering fight 6 (par 37) |
  |---|---|---|
  | as is: 6 AP, 30% heal, Resolve from round 7 | 45% | 49 |
  | boss 7 AP (`--boss-ap 7`) | 80% | 52 |
  | 40% heal (`--heal 0.4`) | 60% | 56 |
  | Resolve from round 6 | 35% | 52 |

  Boss 7 AP is the strongest single change. The AI boss is a scripted bot, not a person, so
  these say which way each knob pushes, not where it should sit.
- [ ] **Taunt frees the boss when the Knight is out of range or sight** (from the implementation
  guide, not one of the open questions, but it changes play). `Targeting._taunted_away_from`.

## Upgrades and encounters

- [ ] **Numbers for the ten behaviour upgrades** follow the design docs where they give one:
  - Chain Bolt: half the Bolt's damage, jumping up to 2 tiles.
  - Afterimage: 3 damage in radius 1.
  - Arcane Ward: shield 4 each turn.
  - Soul Siphon: 2 AP per kill.
  - Pyromaniac: +2 to Burning heroes.
  - Lingering Flames: burning ground for 2 boss turns.
  - Shockwave: push +1 and blocked damage x2.
  - Gravity Well: pull instead of push.

  These were my numbers where the docs gave none: Afterimage radius, Chain reach, flame duration.
  Where: `data/upgrades/*.tres`.
- [ ] **Build tags and the offer lean.** Pyromancer: Wide Blast, Ignite, Lingering Flames,
  Pyromaniac. Frostbinder: Permafrost, Glacial, Shockwave. Arcanist: Overcharge, Chain Bolt,
  Piercing Bolt. Phantom: Quick Blink, Afterimage, Arcane Ward. No build: Deep Reserves,
  Vitality, Soul Siphon, Gravity Well. Owning two of a build makes its other upgrades twice as
  likely to be offered. Where: `build` in each upgrade `.tres`, `Run.BUILD_WEIGHT`.
- [ ] **Fight 6 is a veteran KRRC or a veteran KKRC.** The second party is my pick. Traits as
  the doc lists them: Shield Wall 3, Longbow +1 range (Shot and Aimed Shot), Cleanse removes
  Burning. Where: `data/runs/mvp_run.tres`, `data/traits/`.
- [ ] **Heroes avoid ending on burning ground** with a penalty of 1.0 for every role.
  `HeroProfile.hazard_penalty`.

## Interface

- [ ] **End turn asks every time more than 2 AP would be lost**, not just the first time in a
  run. If that nags, make it once per fight. `Battle.WASTE_WARNING`.
- [ ] **The threat overlay** (tap a hero, "where it can hit next turn"). You saw the Knight's
  cover nearly the whole board: it counted Charge (a wind-up, which lands the turn *after*) and
  Taunt (no damage) from every tile it could walk to. Now only abilities that damage or push at
  once count, walking only as far as the AP left after paying for them, skipping abilities still
  recharging, lines along their lanes, area spells with their blast. The Knight shows walk 4 +
  Strike; wind-ups keep their own striped warning when declared. The Ranger still covers nearly
  everything, because it really can shoot that far. `Threat.tiles`.
- [ ] **1 AP per tile for everyone** (your call, to test for tactical depth). Was 2 tiles per AP
  (the Ranger 3), with spare steps kept for the turn. `move_rate = 1` in each `data/units/*.tres`;
  the step pool still works for any unit given more. Follow-on decisions of mine:
  - **Chilled** used to take a tile per AP off the move rate, which at 1 would do nothing. Now
    each step costs 2 AP while Chilled (`Status.CHILL_STEP_AP`); at the old rate of 2 that comes
    out exactly as before.
  - Heroes then went from 4 to 5 AP a turn (your call). The boss's 6, spell costs and ranges
    are unchanged. See the simulator
    numbers in the commit message before deciding whether to retune them.
- [ ] **Slams.** You asked for push-into-wall damage; it already existed (Force Wave:
  `blocked_damage = 3`, 6 with Shockwave, also when stopped by a pillar or a unit) but looked
  like any other hit. Kept at 3, and made visible instead: the preview says "Knight -3 (slammed
  into the wall)", the hero jolts into the wall with dust and "Slam! -3", and the tooltip says
  when it applies. If 3 feels too small, raise `blocked_damage` in `data/abilities/force_wave.tres`.
- [ ] **Aim assist** while a spell is armed: a tap within 0.9 of a tile (on screen) of a valid
  target goes to the nearest one, measured to the whole figure for units, so a tap on a hero's
  head counts. A tap further off still picks its own tile. `TapAim.REACH`.
- [ ] **Vibration on iPhones is impossible from a web page**: Safari has no Vibration API and
  iOS 26.5 closed the switch-toggle haptic workaround. The title now hides the Vibration toggle
  where the browser cannot vibrate (iPhones, desktops) instead of offering a setting that does
  nothing. `Feel.can_vibrate`. A native iOS build could vibrate; that is outside MVP.
- [ ] **"Evil Archmage"**: the boss's name in the turn list, speech, victory text, tavern
  notices and the title. Code ids and the design document still say archmage.
- [ ] **Hint wording.** The Taunt hint says "single-target spells must aim at the Knight"
  instead of the doc's "Bolt must target the Knight", because the rule covers every
  single-target spell. `scenes/battle/hint_book.gd`.
- [ ] **Long-press is 0.5 s**, and the tooltip shows in the status line rather than a popup.
- [ ] **The upgrade pick** is a full-screen card list. Each card shows the spell icon, the build
  it belongs to and how many of it you own, the effect, and the numbers it changes (before and
  after). A tap selects and a second tap takes it. Taking it goes straight to the next fight's
  Guild notice; there is no separate "Next fight" press any more. Long-press is not used,
  because the card already shows the full text.
- [ ] **Guild notice before each fight:** a flavour line per fight (my wording, wry tone), then
  the party with one line per class. It shows only in the real game flow (`show_notices`), not
  in scenes loaded for tests. Text lives in `scenes/battle/battle_text.gd`.
- [ ] **Undo:** Cancel becomes "Undo move" after a move, back to the start of the turn's moves.
  A cast or End turn clears it, as the design says.
- [ ] **Colour-blind cues:**
  - wind-up tiles are striped
  - burning ground is dotted
  - a tapped hero's threat range is outlined

  The health bar's colour repeats what its length shows. There is no colour-blind setting
  beyond this.
- [ ] **Landscape** (wider than 1.1:1): spells in a two-column panel on the right, with Cancel
  and End turn under them. The turn order stays top-left. The design puts it on the left edge;
  I kept it at the top because the board needs the width.
- [ ] **Still skipped:** pausing, and a confirm when leaving a run.
- [ ] **Game feel.** All timings and sizes are my guesses (`scenes/battle/feel.gd`,
  `spell_fx.gd`, `unit_body.gd`, `event_presenter.gd`):
  - **Hits:** flash white and squash. Hits of 5 or more freeze for 40–100 ms (hit-stop). The camera
    shakes in proportion to damage. Numbers grow with damage, burning ticks are orange, and
    numbers that land together stack.
  - **Looks:** each spell's look comes from its tags. Aimed Shot and Charge are named in a small
    override map, because both are only tagged "physical".
  - **Wind-ups:** a charging hero has a pulsing ring at its feet, and marked tiles throb. A
    harmful wind-up that hits nobody shows "Dodged!" over the boss. A stun or push that cancels
    one shows "Interrupted!".
  - **Deaths:** heroes topple from their feet. The fight's last death plays at about half speed
    and holds for a moment.
  - **Banners:** "Heroes' turn" and "Your turn" show at 1x speed only. At 2x and 3x they are
    skipped, to keep fast play fast.
  - **Vibration:** 12–18 ms when you confirm a move or cast, 20–40 ms when the boss is hit,
    30–80 ms on kills. Android browsers only; iPhone browsers ignore it.
  - **Settings:** "Screen shake" (which also turns off hit-stop) and "Vibration" toggles on the
    title screen, both on by default. There is no in-battle settings menu yet.
  - **Cost:** each cast now takes about 0.2–0.4 s longer at 1x speed. Hero turns at 2x and 3x
    shrink it to match.
- [ ] **Game feel, second pass.** Again, all sizes and timings are guesses:
  - **Aiming preview:** while a spell is aimed, each target's bar blinks the chunk it would lose.
    Its health text turns red and shows the loss ("-5", with shield loss in brackets), and a skull
    marks a kill. I tried the number beside the bar and then "30 → 25"; both overlapped
    neighbours on a phone.
  - **Health bars:** a pale trail drains down 0.28 s after a hit, over 0.35 s.
  - **Refused input:** a spell you cannot cast wiggles, buzzes and says why. A tile out of reach
    flashes a red cross, but only when there is no preview to back out of.
  - **Status looks:** embers for Burning, frost flakes and an icy tint for Chilled, circling stars
    for Stunned, roots for Rooted, and a red tether from a Taunted unit to its taunter. A shield
    is a bubble that flickers when hit and shatters when it breaks.
  - **Idle motion:** heroes breathe and the boss hovers. Units at 30% health or less pulse red.
  - **Entrances:** at a fight's start, heroes wait outside the door while the Guild notice is
    up, then file in once it closes. This plays only in the real game, not in scenarios that load
    the battle directly. Taps work during the walk, and any action snaps them into place.
  - **Callouts:** "Double kill!", "Triple kill!" and "Party wiped!" when one of the boss's casts
    kills several heroes. Burn ticks don't count.
  - **Results:** a win stamps "Victory!", pushes the camera in on the last fall and sparkles round
    the boss. A loss shatters the boss and drains the colour. Either way the board holds 0.6 s
    longer before the pick or the summary. A Frost Nova killing a party of four now plays for
    about 5 s at 1x.
  - **Resolve tension:** the room warms and its edges darken from round 6 (when the Resolve
    warning shows), peaking at round 11.
  - **Menus:** upgrade cards deal in and the selected one lifts. The taken card's picture flies
    to its spell, which flashes gold once the next fight is on screen. Screens fade up from black
    (title to fight, fight to fight). Every button squashes when pressed, and the acting
    turn-order chip pulses.
- [ ] **A reload during an upgrade pick** shows the same offer, then rebuilds the next fight so
  the upgrade is in it.

- [ ] **The game's voice (my draft; rewrite freely).** Every line lives in
  `data/text/lore.tres`, so you can change the wording without touching code:
  - **Named heroes:** each hero gets a first name and a line about them ("who owes the tavern
    forty gold"). Both are drawn from the run seed, so a resumed run meets the same people. The
    names show on the Guild notice and the hero card. The class stays in the name ("Brannoc the
    Knight"), so you can still tell what each hero does. Cast previews keep using class names,
    because that's the information you need when aiming.
  - **Last words:** a hero who falls alone says one line, picked from their name so it's always
    the same line for the same name. Heroes killed together with others get the callout
    instead, and the fight's final blow gets the result.
  - **The Archmage's remarks:** for a dodge, a big hit, low health, a multi-kill or a returning
    legend falling. Each kind at most once a fight, and lines take turns across the run. The
    result gets a remark on the upgrade pick or the run card rather than over the board.
  - **Subtitles:** spoken lines appear just above the spell bar, not over the board, and fade
    after 2.2 s. I first tried the lower board, but there it covered the throne.
  - **The tavern's account:** a lost or won run's card tells how it went, remembers one of the
    fallen (picked by seed), and after a loss names who beat you.
  - **Legends:** after a loss, the heroes still standing come back in the next run, by name, as
    the first hero of their class. The notice says "back: killed you last run" and their card
    says which fight. They are flavour only, with no stat boost. They're kept in the settings
    file, so they outlive closing the game. A won run clears them. Should a legend be tougher,
    say a veteran trait? That's a balance call, so I left it out.

- [ ] **Trophies of the fallen (its own commit, easy to revert).** Every hero killed this run
  leaves their gear on the tile where they fell, for the rest of the run:
  - Knights leave a sword and a shield, Rangers a snapped bow and an arrow, Clerics a book and a
    brass holy symbol.
  - The gear is kept flat and muted, with no unit colours and nothing glowing, and is scaled
    1.3x so it shows on a phone.
  - Its placement within the tile is fixed by the hero's name, so a pile looks the same after
    reloading.
  - At most 24 items lie about; past that, the oldest go first.
  - They are only drawn: they don't block movement or sight.
  - Judge them in `tests/scenarios/trophies.gd`'s screenshots (fight 3 with a pile, a hero's
    threat shown, and a Fireball aimed). To remove them, revert this commit.
- [ ] **The boss's hat is trimmed** (brim pulled in to 60% past the crown, cone 75% as tall)
  rather than scaled: scaling it down at all pushed the skull through the hatband.
  `Figure.trim_hat`, the archmage's `"hat"` look.
- [ ] **KayKit models (free tiers, CC0; my picks of pieces, tints and poses).** The packs you
  linked (Adventurers 2.0, Dungeon Pack 1.1, Skeletons 1.1, Character Animations 1.1, all FREE)
  are kept whole in `Documents\KayKit`. Only the pieces in use are copied to `art/kaykit/`
  (about 2.1 MB, licences included).
  - Units (`scenes/battle/figure.gd`, the `LOOKS` table):
    - Knight: sword and badge shield.
    - Ranger: bow (its quiver is part of the model).
    - Cleric: the Adventurers' Mage, hat hidden, with a staff.
    - Boss: the Skeleton Mage with its skull staff.
    - Size: about one tile tall (scale 0.44). The boss is 1.3 times that, still hovers, and
      stands 0.16 of a tile toward the camera from its tile's centre (your "further down on its
      tile"; I read it as down the screen).
    - Gear: KayKit's own hold points a staff forward, so from an idle hand it hung head-down. Both
      staffs now stand upright, head on top. The shield sits 0.15 out from the fist so the forearm
      no longer pokes through it. KayKit's bow, mounted as shipped, sat backwards in the hand
      (limbs curling at the archer, string on the far side); it is turned over along its length,
      so the string runs between the archer and the bow at full draw and faces up toward the
      body at rest.
    - Facing: a unit turns to face each step it walks and whatever it casts at, and keeps facing
      there. The boss starts each fight facing the doors (its back to the camera) until it acts.
  - Team colours: KayKit paints every model from one gradient atlas, so each class repaints one
    atlas cell in its team colour. That keeps each figure matching its turn-strip chip.
    - Knight: cape and tabard.
    - Ranger: hood scarf and cape.
    - Cleric: cape, plus a cream robe and brown trousers. The staff's green crystals are
      repainted holy gold.
    - Boss: hat and robe, purple instead of crimson.
    - The knight still reads mostly steel-grey, since its blue is on the back.
  - Animation: clips from Kay's free Character Animations pack, baked by
    `tools/bake_animations.gd` into one 100 KB library holding only the 9 clips in use.
    - Idle: Idle_A loops; the ranger idles with its bow (Ranged_Bow_Idle).
    - Walking_A plays (sped up 2.5x) while a unit hops from tile to tile.
    - Acting: the knight chops (Melee_1H_Attack_Chop, started from the raised sword); the ranger
      looses (Ranged_Bow_Release, from full draw); the cleric and the boss thrust their staffs
      (Ranged_Magic_Shoot). Each is timed so the blow or release lands as the effect sets off.
    - Hit: the knight blocks (Melee_Block_Hit), the others flinch (Hit_A), alongside the white
      flash and squash.
    - Death_A replaces the old topple: the unit falls, turns a little, then sinks and fades.
    - Not used: KayKit's overhead spell raise, because it turns an upright staff upside down; the
      Skeletons' own idle and death, because the boss's hat hides its face in them.
  - The board (`board_view.gd`):
    - Floor: KayKit small floor tiles, cracked ones on the "worn" cells and wood on the doors,
      tinted darker and cooler (alternate rows a shade apart), the throne tile tinted gold.
    - Walls: a KayKit wall face on the side facing the floor, with plain dark stone filling the
      rest of the wall cell.
    - The near row: KayKit's low railing.
    - Pillars: KayKit pillars, 0.82 wide and 1.04 tall (1.3 times their first size, as you asked).
    - Sizes and layout are unchanged.
  - Torches (`lair_dressing.gd`) are KayKit's mounted torch, keeping the faked glow and floor
    light. The arch over the doors is still a plain lintel, recoloured to match.
  - Portcullis (your request): iron bars with spiked feet in the arch, built in code (KayKit's
    gated wall has its bars baked into the wall). It is up while the party waits and walks in,
    and drops in 0.22 s once the last hero is inside (at once if you act first), with a small
    shake, a buzz and dust. It stays down for the rest of the fight, and is down from the start
    when a fight resumes without the Guild notice. It stands beyond the door tiles, so it hides
    none.
  - Model textures import lossless at 512 px, never VRAM-compressed, so they work on phone
    browsers that lack desktop texture formats.

## Audio

The one_note addon (your single-sample sound system) is in, copied as-is into `addons/one_note/`
with its `Sound`, `Sfx` and `Music` autoloads. The guitar note is `audio/guitar_c3.wav` and the
kit is `audio/sound_kit.tres`. The sounds are data, in `data/sounds.tres` (`SoundBook`: each a
list of note, glide and cluster steps). `GameSounds` (`scenes/game_sounds.gd`) plays them through
the addon's `Sound` gestures; it is a plain class, not a fourth autoload.

- [ ] **Listen on the sound board, on your phone.** Tap Sound test on the title screen (your
  request; it used to hide behind five taps on the build stamp). Every sound has a row: a play
  button and a line on when the game plays it (the `when` text in `data/sounds.tres`). The
  Music rows play the theme in each mood. The board ignores the Sound setting; Back puts the
  music back as the setting has it. On a desktop run, Reload picks up edits to
  `data/sounds.tres` without a restart.
- [ ] **Every sound is picked by measurement, not by ear.** `python tools/render_sounds.py`
  renders each one as the addon would play it into `.sound_renders/`, as a WAV, a spectrogram
  and `report.html`, and measures it. The second pass, now in the game, follows three rules:
  - **D minor only,** the music's key, so sounds never clash with it.
  - **Phone speakers first.** They play little under about 300 Hz. In the first pass, boom, slam,
    the portcullis and the boss's hurt and death were 96-98% energy below that, so on a phone
    they came out quieter than a click. Their weight now sits on MIDI 50-62, and the deep notes
    are a quiet extra for headphones.
  - **Loudness by importance,** levelled on the phone-speaker number. About -18 dB for the
    wind-up warning, the boss being hit, the final blow and victory or defeat. About -22 dB for
    hits, deaths and spells. About -25 dB for turn changes, healing and screens appearing.
    About -29 dB for taps and clicks, which you hear all game. Steps are about -33 dB. Nothing
    peaks above -3 dB.

  What plays where:
  - **Board taps:** a soft tick for picking a move tile, two notes for aiming a spell, a rising
    pair for inspecting a hero.
  - **Buttons:** every button clicks as it goes down. Arming a spell, Cancel, Undo and End turn
    also have their own sounds, and the "AP left, really end?" warning has a falling pair.
  - **Refusals:** a refused spell or tile plays a dissonant double note.
  - **Screens:** a strum when the Guild notice opens, a lighter one when an upgrade offer
    appears, and a long one for the run summary. Picking an upgrade card clicks, and taking
    it plays a rising arpeggio.
  - **Units:** a step per tile walked, hits (a lighter one on heroes, a deeper thud on the
    boss, louder for big hits), slam, push, heal, a shield going up and breaking, hero death,
    the final blow and the boss's fall.
  - **Statuses:** a crackle for burning, an icy shimmer for chilled, a creak for rooted, a
    wobble for stunned, a ping when a status is resisted, and a whoosh when burning ground
    is placed.
  - **Spells:** one cast sound per spell look, a boom when a fireball lands, vanish and appear
    for Blink, a rising warning when a wind-up is declared, a whoosh on a dodge and a clang on
    an interrupt.
  - **The fight:** a creak as the party walks in and a clank when the portcullis drops. Up for
    "Your turn" and down for "Heroes' turn". A sting for multi-kills, and the victory and
    defeat jingles.
- [ ] **No babble.** The addon's Babbler could voice barks and last words; skipped, as you asked.
- [ ] **Music: a layered battle theme, on by default** (your request for a proper theme; it
  replaces the 25-second loop). `audio/battle_theme.tres` (a `MusicTheme`), played by
  `scenes/layered_music.gd`, my own small sequencer on the addon's `Sound.play_note`. The
  addon's `Music` player plays one fixed song, so it could not do the design doc's layers. Its
  autoload stays registered but unused.
  - **Shape:** D minor, 88 bpm, plucked eighth notes. A 32-bar chord chart (87 s) under a
    64-bar melody, two different passes, so the whole thing runs about three minutes before it
    repeats. The second half of the chart turns to the relative major for a few bars, then
    takes a flat-II (E flat) turn before the A major that leads home. The second melody pass
    starts sparse, with whole bars of silence, then climbs to the piece's high point. The
    melody sits on D4-A4, where a phone plays it. High notes are short accents, since the
    sample is short up there.
  - **Moods** (layers fade over about two seconds; only new notes change, so no seams):
    - calm (title, Guild notice, upgrades, summary, after the result): a pulse and the
      melody.
    - your turn: adds a bass heartbeat (headphones mostly) and a slow high arpeggio.
    - the heroes' turn: the arpeggio gives way to a staccato marching part.
    - a hero's wind-up pending: a rubbing A/B-flat semitone, 5 bars long, so it drifts against
      the bar. It plays over whichever turn it is.
  - **Levels**, by `python tools/render_sounds.py --music`: louder from calm to danger. On a
    phone speaker every mood stays below the quietest interface sounds (about -34 against
    their -29), so taps cut through. At most 7 notes ring at once, out of 32 voices.
  - Not done: a separate menu loop (the calm mood serves).
  - TODO(review): composed and levelled by measurement; nobody has heard it.
- [ ] **iPhone silent switch:** Safari mutes web audio entirely while the ring/silent switch is
  on silent. On the first sound the game declares itself a playback app
  (`navigator.audioSession.type = "playback"`, iOS 17+), so it plays like a video does. The
  catch: that pauses other audio (a podcast, Spotify) while the game plays. "ambient" would
  mix with it, but goes silent again on the switch. Set in `GameSounds._wake_web_audio`.
- [ ] **Web audio mixes in "Stream" mode** (`audio/general/default_playback_type.web=0` in
  `project.godot`; Godot's web default is "Sample"). In Sample mode every note copies the whole
  guitar sample (about 1 MB) into a new Web Audio buffer and builds a node chain for it. With the
  music playing several notes a second, iPhone Safari reloaded the page after some minutes of
  play (Godot's open bug godotengine/godot#116750, which Stream mode avoids). Stream mode mixes in
  the engine and hands the browser one steady stream. The catch: this build has no threads, so
  the mixing runs on the main loop. A long hitch (over the 50 ms `output_latency.web`) can click.
  If you hear crackle on the phone, raising that latency to 80-100 ms is the knob.
- [ ] **Settings:** "Sound" and "Music" toggles on the title screen, in a second row under the
  shake and vibration toggles. Saved in the settings file. The battle has no settings screen, so
  they can only be changed from the title.
- [ ] **Tests quit quietly:** quitting while a sound plays leaks its playback, so the GUT run
  calls a post-run hook (`tests/post_run.gd`, set in `.gutconfig.json`). It silences everything,
  waits out sounds with delayed steps, silences again and waits two frames before quitting.
- [ ] **The addon's `examples/` folder is exported too** (a demo scene and a song, a few KB).
  Leaving it out needs an export filter change, which I did not make.

## Web and build size

- [ ] **Hosting: use a host that compresses files on the fly** (GitHub Pages, Cloudflare Pages
  or Netlify). The download is then about 10.3 MB instead of 39.7 MB, inside the 20 MB target.
  For phone tests on your own network, keep using `python tools/serve_https.py`. The repo has no
  git remote yet, so I set up no deploy workflow.
- [ ] **Web export uses a trimmed engine** (you approved building it). It is 18.4 MB raw and
  5.4 MB gzipped, against 39.5 MB and 10.1 MB for the stock engine. Built by
  `tools/build_web_template.py` into the git-ignored `build/templates/`. What it leaves out:
  - advanced GUI controls
  - 2D physics and the 3D physics engine
  - navigation and XR
  - deprecated APIs
  - every module except GDScript, GridMap, the fallback text server, FreeType, SVG and WebP

  Two things to know:
  - **The 3D physics server stays in.** Godot 4.7.2's GridMap does not compile without it, so the
    browser console shows a harmless "dummy PhysicsServer3D" warning. Setting
    `physics/3d/physics_engine` to Dummy in project.godot would silence it; I did not change
    project.godot.
  - **It found a bug.** `Image.create` is deprecated, so the trimmed engine rejected it; fixed to
    `Image.create_empty`. Future code that uses a removed feature fails only in the web build,
    so test the export in a browser after using a new engine feature.

  A fresh checkout without the template exports with the stock engine.
- [ ] **PWA settings.** On, locked to portrait, with cross-origin isolation headers off (threads
  are off). The service worker could not be tested in the in-app browser. Check that an iPhone
  picks up a new build: the build stamp is on the title screen and in the battle's corner.
- [ ] **When the KayKit art arrives,** import its texture atlas as lossless, or turn on the
  export's mobile texture compression. iPhones may not load the desktop compressed formats.

## Simulator baseline

Numbers to compare the next change against, from `godot --headless -s tools/sim.gd -- --battles 10`
(AI on both sides, boss at full health, no upgrades). They are not a measure of human play.

| Party | Fight | Boss wins (before / after Resolve) | Rounds (before / after) |
| --- | --- | --- | --- |
| KR | 1 | 100% / 100% | 5.0 / 5.0 |
| RR | 2 | 100% / 100% | 3.7 / 3.7 |
| KC | 2 | 100% / 100% | 5.4 / 5.4 |
| KRC | 3 | 100% / 100% | 7.4 / 7.4 |
| KKC | 4 | 100% / 100% | 8.3 / 7.3 |
| RRC | 4 | 100% / 100% | 6.9 / 7.0 |
| KRRC | 5 | 50% / 40% | 10.6 / 9.6 |
| KRRC veterans | 6 | 50% / 30% | 10.2 / 9.2 |
| KKRC veterans | 6 | 20% / 0% | 11.4 / 8.8 |

- [ ] **Read this as:** Resolve shortens the long fights by about a round, as intended, but they
  are still past the 4 to 6 round target. It also makes the AI boss lose fights 5 and 6 more
  often, and that boss plays worse than a person. Judge Resolve's start round from real
  playtests, not from this table.
- [ ] **Bug the simulator found, now fixed:** the AI could choose a teleport while Rooted, which
  the rules refuse. Heroes have no teleports, so the game was not affected. The AI now skips
  any cast the rules would refuse (`HeroAI.decide`, with a test).
