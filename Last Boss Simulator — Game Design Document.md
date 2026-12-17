# Last Boss Simulator — Game Design Document

Dec 10, 2026 · @Thor-Stian Follstad

## At a glance

**You are the final boss. They keep coming.** A turn-based tactics roguelite for phone browsers, in which you defend your throne room against party after party of heroes, growing more dangerous with every pick of power.

|  |  |
| --- | --- |
| Genre | Turn-based tactics with roguelite runs |
| Player role | The boss in its own throne room, alone against parties of 2–4 heroes |
| Platform | Mobile web first (iPhone Safari is the primary target), desktop web second |
| Engine and art | Godot 4.7 with KayKit low-poly assets |
| Session | One encounter in 2–3 minutes. One run in 15–20 minutes. |
| Input | One thumb, portrait. Tap to preview, tap again to confirm. |
| Audience | Players of Into the Breach, Slay the Spire and Divinity who want a short tactical game on their phone |
| MVP | One boss (the Archmage), three hero classes, six encounters, 17 upgrades, one room |

The systems behind this document are specified in [MVP Systems & Architecture](https://claude.ai/artifact/QuaAxYM4rgzFdekPaVzpVq), which also holds the implementation guide. Where the two disagree, that document wins on numbers and rules, and this one wins on intent.

## Player fantasy and design pillars

The fantasy is being the thing every hero story ends with: overwhelming in power, alone, and outnumbered. Each pillar below protects part of that, and a feature that serves none of them waits.

1. **Overwhelming, but outnumbered.** The boss is far stronger than any single hero and weaker than a well-played party. Every turn should feel like one big move against many small ones. *Test:* does this make a boss turn feel more decisive, or a hero turn more threatening?
2. **Read the room.** Heroes telegraph their strongest moves and damage is deterministic, so a loss is always explainable. Winning comes from reading the board, not from luck. *Test:* can the player see why it happened before it happens?
3. **Every pick changes the plan.** Upgrades alter how a spell behaves, not only its numbers. By encounter 4 two runs should play differently. *Test:* would a player describe this upgrade with a verb rather than a percentage?
4. **A full fight in a bus stop.** One encounter fits in 2–3 minutes, one thumb, any orientation. The game respects that it is played in short gaps. *Test:* does it work one-handed, in portrait, with the sound off?

Three things this game is not: a dungeon builder, a management sim, or a game about luck. Those belong to other games in the comparison section further down.

## Setting, tone and story

The tone is wry villainy: the boss is genuinely dangerous, and the world around it is gently absurd. KayKit's chunky, toy-like models suit that far better than grimdark, and light comedy forgives the repetition a roguelite needs. Everything in this section is a proposal to react to.

**Premise.** The Archmage has held the Tower at the edge of the realm for three hundred years. Every spring the Adventurers' Guild posts a notice: *slay the Archmage, claim the hoard*. Every spring, parties come. One run is one season of heroes, and the Guild sends harder parties as the season goes on.

**Who the heroes are.** Not villains and not saints. Earnest, underpaid, slightly overconfident professionals. The Knight is on a five-year contract, the Ranger is chasing a bounty, and the Cleric was promised this would be a safe first posting.

**How story is delivered**, all of it skippable and none of it needed to play:

- One line of hero banter as a party enters, drawn from a pool per class and per party mix.
- A short Guild notice before each encounter that names the party, as a run's flavour text.
- A season summary when a run ends, written as the Guild's report: "Heroes lost: 14. Archmage status: unbothered."
- Boss taunts on a kill or a near miss, at most one per turn so they never slow play.

**Working title.** "Last Boss Simulator" says what the game is and works for a portal listing. Keep it unless a playtester calls it confusing.

## Core loops

Four loops nest inside each other, and each one answers a different question. The turn asks "what is the best move now?", the encounter "can I survive this party?", the run "is my build strong enough for the finale?", and the meta loop "what do I want to try next?".

&#91;embedded content: core loops · turn inside encounter inside run inside meta\]

Most play time is spent in the boss turn, so that is where polish goes first. The meta loop is drawn dashed because it arrives after the MVP. A run must be satisfying without it.

## Combat rules in brief

Combat is individual turns on a 9×11 square grid, paid for with action points, with no dice anywhere. This is the summary a new team member needs; the systems document holds every number.

| Rule | In one line |
| --- | --- |
| Board | 9 columns by 11 rows, portrait. Throne at the top, hero door at the bottom, 4–6 pillars between. |
| Movement | 8-way. A diagonal costs the same as a straight step but cannot cut a wall corner. |
| Turn order | Every unit acts once per round in a fixed initiative order shown as a portrait strip. |
| Action points | The boss gets 6 a turn and banks up to 2. Each hero gets 5. Every step costs 1 AP (2 while Chilled); spells cost 1–3. |
| Damage | Deterministic. Every preview is exact. |
| Telegraphs | A hero's strongest move is a wind-up: it marks tiles and resolves on that hero's next turn. The boss can step off, or push or stun the hero to cancel it. |
| Statuses | Burning, Chilled, Rooted, Stunned, Shielded, Taunted. Heroes never stun the boss. |
| Victory | All heroes dead. Defeat: the boss dies. |

**What a good boss turn looks like.** The Ranger has marked a line through the throne with Aimed Shot, the Knight is two tiles away, the Cleric is hiding behind a pillar. The boss spends 1 AP to Blink out of the line, 3 AP on a Fireball that catches the Knight and the Cleric together, and 2 AP on a Bolt to finish the Ranger before it fires. The best turns resolve three threats at once.

## The boss

The MVP has one boss, the Archmage: a fragile, mobile caster who wins by controlling space. Each later archetype answers the same hero parties with a different verb.

### The Archmage

60 health, 6 AP, initiative 12. The fantasy is the cold, untouchable sorcerer who is never quite where you swung.

| Spell | Role in the kit | What it asks of the player |
| --- | --- | --- |
| Arcane Bolt | Reliable single-target damage | Who dies first? |
| Fireball | Area damage plus Burning | Are they clumped? Can I wait until they are? |
| Frost Nova | Peels melee off the boss | Am I surrounded, or about to be? |
| Force Wave | Push in a line, cancels a wind-up | Which telegraph matters most this turn? |
| Blink | Short teleport | Where is safe next round, not just now? |

**Playstyle the kit rewards:** stay at range, break sight with pillars, punish heroes that bunch up, and save Force Wave for the wind-up that would hurt most. The Archmage loses when it is cornered with Blink on cooldown.

**Signature moment:** Force Wave pushes the Knight into the Ranger, cancelling a Charge and dealing blocked damage to both. The tutorial hints and the store page should show that moment.

### Later archetypes

Each archetype is a new boss definition with its own kit and upgrade pool, on the same rules. Make them in this order, because each needs a little more of the engine than the one before.

| Archetype | Verb | Fantasy | New system it needs | KayKit source |
| --- | --- | --- | --- | --- |
| Archmage (MVP) | Control | Untouchable sorcerer | None | Skeleton mage |
| Warlord | Smash | Unstoppable juggernaut on a 2×2 footprint, slow and huge | Multi-tile units, knockback chains | Skeleton Golem (paid tier) |
| Necromancer | Summon | Commands a growing horde | Boss-side AI units, minion upgrades | Necromancer (paid tier) and the free skeletons |
| Trapmaster | Prepare | Rearranges the room between and during fights | Changing tiles, hazard placement | Dungeon pack props |

The Warlord is the strongest second boss: it shares the Archmage's "one unit" shape, so it tests whether the engine generalises before minions add a second AI team.

## The heroes

Three classes, each posing one clear question to the boss. A player should be able to name what each hero wants within their first encounter, from how it moves alone.

|  | Knight | Ranger | Cleric |
| --- | --- | --- | --- |
| Role | Tank | Ranged damage | Healer |
| Question it poses | Can you escape me? | Can you hide from me? | Can you outpace me? |
| Wants to | Stand adjacent to the boss, between it and the weakest ally | Hold 5–6 tiles away with clear sight | Stay out of sight, 3–4 tiles behind the line |
| Health, initiative | 30, 10 | 16, 14 | 14, 8 |
| Wind-up | Charge: rushes a lane and Roots | Aimed Shot: a long line of heavy damage | Prayer: heals every hero |
| Personality | Dutiful, by the book, quotes the contract | Cocky bounty hunter, keeps score | Nervous first posting, apologises to the boss |
| KayKit model | Knight | Hooded rogue with a crossbow | Mage, recoloured white and gold |
| Colour key | Steel blue | Forest green | White and gold |

**Behaviour should read as personality.** The Knight never retreats. The Ranger kites and repositions every turn. The Cleric hangs back and moves only to heal or hide. If players can predict a hero, the telegraphs and the AI are doing their job.

**Veteran heroes** appear in encounter 6 with one trait each and a visible mark (a gold trim or badge) so the player knows this hero is different before it acts.

**Party banter** comes from a small pool keyed to class pairs. Knight and Cleric argue about safety rules; two Rangers argue about who gets the bounty. Ten lines per pair is enough for the MVP. The model row assumes the Adventurers pack's free tier holds a knight, a hooded rogue and a mage, with a crossbow among its weapons. Check the names against the pack before modelling starts.

## Encounters and the difficulty curve

A run is six encounters, and each one introduces at most one new problem. Parties are authored and the run seed picks one per slot, so the curve is designed rather than rolled.

| Slot | Party size | Possible parties | New problem it introduces |
| --- | --- | --- | --- |
| 1 | 2 | Knight + Ranger (always, on a first run) | Melee pressure and a ranged threat at once |
| 2 | 2 | Ranger + Ranger, or Knight + Cleric | A damage race, or a healer to hunt |
| 3 | 3 | Knight + Ranger + Cleric | The full trinity: Taunt protects the back line |
| 4 | 3 | Knight + Knight + Cleric, or Ranger + Ranger + Cleric | Lockdown, or two lines of fire |
| 5 | 4 | Knight + Ranger + Ranger + Cleric | Two Aimed Shots to dodge each round |
| 6 | 4 | Any four, each a veteran with one trait | Every hero has a twist |

Difficulty rises through party size, then composition, then veteran traits. Hero numbers stay the same all run, so a player's read of a Knight in encounter 1 still holds in encounter 6.

&#91;embedded content: par losses and 30% heal from the systems document's balance targets · 6 encounters\]

The first two heals overflow the 60 cap, so clean early wins bank nothing; from encounter 3 onward every point lost is carried into the next fight.

**The attrition rule.** Health carries over and the boss heals a tunable share after each win, 30% to start. A flawless early game banks nothing because the heal overflows; a sloppy one costs the run four fights later. That gap between a clean and a messy win is what makes every encounter matter.

**Later:** an optional elite encounter offered between slots 3 and 4, harder but paying two upgrade picks. It is the first meaningful risk choice outside combat, and it costs nothing new to build.

## Progression

The MVP has in-run progression only: five upgrade picks per run. Meta-progression comes after, and when it does it should widen choice rather than add raw power, so a skilled player on their first day can still win.

### Inside a run

After each win the player picks 1 of 3 upgrades. Each spell holds two; passives are unlimited. The 17-upgrade pool sorts into build directions that the offers should nudge towards:

| Build | Core upgrades | Plays like |
| --- | --- | --- |
| Pyromancer | Lingering Flames, Ignite, Pyromaniac, Wide Blast | Set the room on fire and make heroes walk through it |
| Frostbinder | Permafrost, Glacial, Shockwave | Lock heroes down and pick them apart |
| Arcanist | Chain Bolt, Piercing Bolt, Overcharge | Line heroes up and delete them |
| Phantom | Quick Blink, Afterimage, Arcane Ward | Never be where the hit lands |

Offers draw at random from the pool. Once the player owns two upgrades from one build, raise the odds of a third from that build, say from 1 in 3 to 1 in 2, so builds come together often enough to be felt.

### Between runs (after the MVP)

A run earns **Infamy** from heroes slain and encounters cleared, kept even on a loss. Infamy unlocks breadth:

| Unlock | Cost tier | What it adds |
| --- | --- | --- |
| New upgrades in the pool | Low | More build variety for the same boss |
| New hero classes in parties | Low | New questions for known bosses (the game unlocks harder content for you) |
| Alternate starting spells | Medium | Swap one of the five base spells for a variant |
| New bosses | High | Warlord, Necromancer, Trapmaster |
| Heat levels | Earned by clearing | Optional modifiers that make runs harder for players who want them |

No permanent stat boosts. Heat levels carry the long-term challenge the way Slay the Spire's ascension does, and they cost nothing new to build.

## The lair

The MVP has one room, and its layout is a design tool, not decoration: pillar placement decides how long the Ranger has sight and whether the Knight can be kited. Build it in the grey-box first and change it freely until the second playtest.

A starting layout, with row 0 at the throne end:

```
    0 1 2 3 4 5 6 7 8
 0  # # # # # # # # #
 1  # . . . . . . . #
 2  # . . . T . . . #
 3  # . P . . . P . #
 4  # . . . . . . . #
 5  # . . . P . . . #
 6  # . . . . . . . #
 7  # . P . . . P . #
 8  # . . . . . . . #
 9  # . . . . . . . #
10  # # # D D D # # #
```

`T` is the throne tile and the boss's start, `P` a pillar, `D` the gateway where heroes enter: wall to the rules, where the portcullis stands, and `#` wall. That leaves a 7×9 playable floor.

**Rules for the layout:**

- The throne sits two tiles off the back wall so the boss is never cornered at the start.
- Every pillar casts shadow on at least one tile the Ranger would want, so hiding is always a choice.
- No dead ends. Every floor tile should have at least three walkable neighbours, which also keeps the hero AI out of awkward corners.
- The room is mirror-symmetric so neither flank is a safe default.

**Hazards, after the MVP.** The Trapmaster boss turns the room into a weapon, and other bosses could buy one hazard per run as an upgrade: spike floors, a collapsing pillar, a brazier that sets adjacent tiles burning. Each is a ground effect or a changing tile, which the architecture already plans for. Further rooms come with later bosses: a crypt for the Necromancer, a forge for the Warlord.

## Screens and UX

The MVP needs six screens, and the player spends almost all of a run on one of them. Everything outside battle should take one or two taps.

&#91;embedded content: screen flow · 6 screens, one loop per encounter\]

After a win the run loops through the upgrade pick and the next Guild notice; the run summary closes both a won and a lost run. A returning player with a saved run skips the title and lands on the Guild notice.

**The battle screen**, portrait, top to bottom:

| Zone | Holds |
| --- | --- |
| Top bar | Turn-order portraits, round number, pause |
| Board | The room, units, health bars, overlays, floating numbers |
| Status line | One line of hint or ability text, AP pips |
| Action bar | Five spell buttons and End Turn, within thumb reach |

In landscape the action bar moves to the right edge and the turn order to the left. Controls are preview-then-confirm throughout: tap to see exactly what will happen, tap again to do it. The full input table is in the systems document.

**The upgrade pick** shows three cards, each with the spell it attaches to, a one-line effect and a mini before-and-after of the spell's numbers. A long press shows the full text; a tap selects; a second tap confirms.

## Art direction

Readability on a phone screen beats atmosphere every time it has to choose. KayKit's low-poly, flat-shaded style already reads well small; the job is to keep everything added on top just as clear.

**Camera.** Fixed orthographic camera, tilted about 50 degrees, whole board in view, no rotation. Orthographic keeps far tiles as easy to tap as near ones and keeps the grid honest.

**Palette and colour roles.** Colour carries meaning, so reserve it:

| Colour | Means | Never used for |
| --- | --- | --- |
| Arcane violet | The boss, its spells, its move range | Decoration |
| Warm red-orange | Hero threats: wind-up tiles, threat range | Fire on the boss's side, which uses a deeper orange plus a flame pattern |
| Cool white-blue | Valid targets and selection | Frost effects, which add a crystal pattern |
| Hero team colours | Knight steel blue, Ranger green, Cleric gold | Anything else |
| Muted stone greys | The room | Anything interactive |

The room stays desaturated so units and overlays pop. Every danger colour also carries a pattern (stripes for wind-ups, flames for burning ground), so meaning survives colour blindness and bright sunlight.

**Effects.** Short, punchy, under 0.6 seconds each at normal speed. Every effect ends in a clear state change: a number, a status icon, a unit that moved. Simple particles and flat meshes only; the Compatibility renderer and a phone's GPU set the ceiling.

**Lighting.** One warm directional light from the throne side and flat ambient fill. Shadows only if they hold frame rate on a mid-range phone; blob shadows otherwise.

**UI style.** Dark parchment panels with gold trim to match the Guild theme, large icons, numbers in a bold rounded font. Every status has an icon readable at 24 px.

**Character identity at a glance.** Each class has one silhouette feature visible at phone size: the Knight's shield, the Ranger's hood and crossbow, the Cleric's tall hat. Test by screenshotting the board on a phone and asking someone to name each hero.

## Audio direction

The game must be fully playable muted, since many phone players will have the sound off. Audio adds weight and personality; it never carries information that is not also on screen.

**Music.** One combat loop of 2–3 minutes with a calmer layer for the boss's turn and a tenser layer when a wind-up is pending. Crossfade between layers rather than switching tracks. A short sting on victory and on defeat, and one quiet loop for menus and the upgrade screen. Style: chamber orchestra or a small folk ensemble with a playful edge, to match the wry tone.

**Sound effects**, about 30 for the MVP:

| Group | Sounds |
| --- | --- |
| Boss spells | One cast and one impact per spell, Blink's whoosh, Burning's crackle |
| Heroes | Footsteps per class, a hit and a death per class, one wind-up warning shared by all |
| Interface | Tap, arm ability, confirm, invalid tap, end turn, AP spent |
| Run | Party enters, upgrade picked, run won, run lost |

**Voice.** No recorded dialogue in the MVP. Short vocal grunts and barks per class ("Hup!", a startled yelp) add character cheaply. Banter stays as on-screen text.

**Technical limits that shape this.** On the web, Godot's default audio mode has low latency but no audio effects such as reverb, so bake any reverb into the sound files. Audio starts only after the player's first tap, which the title screen's "Tap to start" covers. Keep total audio under 3 MB so it does not dominate the download.

## Accessibility

A turn-based game with no timers and deterministic rules is already more accessible than most. These choices keep it that way, and most cost nothing if made before the UI is built.

| Need | What the game does |
| --- | --- |
| Colour vision | Every colour-coded overlay also has a pattern or icon. A palette setting swaps the red-orange threat colour for one that holds up under the common colour-blindness types. |
| Motor | No timers, no drag gestures, no long-press needed to play. Targets are at least 44 px and taps snap to the nearest valid tile. Preview-then-confirm makes every action undoable until the second tap. |
| Reading | Short ability text, numbers over words, icons on every status. All flavour text is skippable. |
| Hearing | No information is carried by sound alone. |
| Pace | Hero-turn speed of ×1, ×2 or ×3, plus a skip. Reduced-motion setting removes camera shake and shortens effects. |
| Text size | A setting with two larger UI scales, which works because the UI is built on containers rather than fixed positions. |
| Cognition | The turn-order strip and wind-up markers mean nothing important has to be remembered. Tapping any hero shows its full state. |

The settings menu therefore needs five entries for the MVP: sound, music, hero speed, reduced motion and colour palette. Text size can follow in version 1.

## Comparable games

Playing the villain against heroes is an established niche on PC, but the existing games put you in charge of a dungeon or a team. Here you are one unit on a tactical grid, on a phone, in two-minute fights. That is the gap.

| Game | What it is | Take | Avoid |
| --- | --- | --- | --- |
| [Legend of Keepers](https://store.steampowered.com/app/978520) | A dungeon-management roguelite: you place traps and monsters, adventurers crawl through, fights are turn-based, and a master waits at the end | Corporate-comedy tone; master bonuses that carry between runs | The management layer between fights, which would not fit 2-minute sessions |
| [Rogue Lords](https://www.pcgamer.com/rogue-lords-a-roguelike-where-you-play-the-devil-is-out-now) | A roguelike where you play the Devil with a team of famous villains, and can spend health to cheat the rules mid-fight | The fantasy of breaking rules the heroes must follow | A team of villains, which dilutes the lone-boss fantasy |
| [Iratus: Lord of the Dead](https://www.pcgamer.com/au/iratus-lord-of-the-dead-is-like-darkest-dungeon-except-youre-the-bad-guy) | Darkest Dungeon reversed: a necromancer builds minions from fallen heroes and fights in turn-based battles | A model for the Necromancer archetype later | Side-view lanes instead of positional tactics |
| [Into the Breach](https://kotaku.com/into-the-breach-the-kotaku-review-1823365331) | Tactics on tiny grids where enemies telegraph every attack and nothing is random | Telegraphs, pushes, deterministic damage, tiny boards that read at a glance | Telegraphing every action, which turns fights into pure puzzles |
| Slay the Spire | The roguelite deckbuilder that set the run template | Pick one of three after each fight; ascension levels for long-term challenge | Run length: its runs take an hour or more |
| Divinity: Original Sin 2 | Party tactics RPG | The action point economy and environmental combos | Long turns and complex elemental surfaces |

**Positioning line:** "Into the Breach meets the final boss fight, on your phone."

None of the four reverse-perspective or telegraph games above is built for phone browsers, which is where the gap is widest.

## Platform, distribution and business model

Release the MVP free on itch.io for feedback, then decide between a web portal and a paid release once playtests show whether people finish runs and start another. No business decision is needed before then, but two portal limits are worth building to from the start.

| Route | How it pays | What it asks of the game | Fit |
| --- | --- | --- | --- |
| itch.io, free | Optional donations | Nothing beyond a working build | MVP and playtests |
| [Poki](https://sdk.poki.com/deals) | Ad revenue share; [100% on traffic you bring, 50/50 on Poki's](https://app.cinevva.com/guides/publish-game-poki) | Curated entry, an initial download [under 8 MB](https://app.cinevva.com/guides/publish-game-poki), its ad SDK, and a web-exclusive deal [by default for 5 years](https://playgama.com/blog/business-faqs/should-i-go-exclusive-with-one-web/) | Strongest reach, hardest size limit |
| [CrazyGames](https://docs.crazygames.com/requirements/technical/) | Ad revenue share after full launch | Initial download of 50 MB or less, and 20 MB or less for its mobile homepage | Easier entry, still needs a lean build |
| Steam and native mobile | A one-off price | Desktop and native builds, store pages, a longer content tail | Version 1 or later, if the web version proves the loop |

**Build to 20 MB from day one.** That keeps the CrazyGames mobile homepage open, makes load times good on a phone, and leaves Poki's tighter target reachable with an optimised export template and compressed textures. Track the build size in every release note.

**If the game uses ads,** they go only between encounters or after a run, never during a fight. A rewarded ad could offer one extra upgrade reroll per run. Nothing should be sold that changes power.

**Portal fit already designed in:** short sessions, instant play, no account, mobile and desktop support. Portals also want players to land straight in gameplay, which argues for skipping the title screen on return visits.

## Content scope

The MVP proves the loop with the least content that can; version 1 adds the second boss and meta-progression, which is what makes the game worth returning to. Counts are targets, not promises.

| Content | MVP | Version 1 | Later |
| --- | --- | --- | --- |
| Bosses | 1 (Archmage) | 2 (+ Warlord) | 4 (+ Necromancer, Trapmaster) |
| Spells per boss | 5 | 5, plus 1 alternate each | 5, plus 3 alternates each |
| Upgrades | 17 | 35 | 60+ |
| Hero classes | 3 | 5 (+ Rogue, Battlemage) | 7 |
| Veteran traits | 3 | 10 | 20 |
| Encounters per run | 6 | 6, plus optional elites | Branching routes |
| Rooms | 1 | 2 | One per boss |
| Hazards | 0 | 3 | 8 |
| Meta-progression | None | Infamy unlocks, 5 Heat levels | 15 Heat levels |
| Settings | 5 | 6 (+ text size) | Plus language |
| Music tracks | 1 combat, 1 menu | 3 | One per room |
| Sound effects | About 30 | About 60 | About 100 |
| Banter lines | About 60 | About 200 | About 400 |
| Languages | English | English, plus 2 | By demand |

Everything in the MVP column is already designed in this document and the systems document. Everything to its right is proposed, and none of it should start until the MVP playtests say the core loop works.

## Roadmap

Five phases, each closed by a gate that must pass before the next starts. There are no dates here on purpose; the gates are what matter, and the most important one comes before any art is made.

&#91;embedded content: roadmap · 5 phases, each closed by a gate\]

Phases 1 to 3 map onto steps 1 to 8 of the build order in the systems document, and phase 4 onto step 9. If gate 2 fails, change the rules and the room, not the art: retune AP, move pillars, rework a spell, and playtest again.

## Risks

The biggest risk is design, not technology: one boss against three AI-driven heroes may feel solved after a few runs. The second is Safari. Both are cheap to test early and expensive to discover late.

| Risk | Likelihood | Impact | Early warning | Response |
| --- | --- | --- | --- | --- |
| One boss feels solved by run 5 | Medium | High | Testers repeat the same opening every encounter | More build-defining upgrades, then veteran traits, before adding content |
| Hero turns feel slow to watch | High | Medium | Testers look away during hero turns | Speed settings, grouped animations, tighter AI pacing |
| Hero AI looks dumb | Medium | High | Testers laugh at a hero rather than with it | The AI debug table, map tweaks, a stronger Protection consideration |
| Safari crashes or reloads | Medium | High | WebGL context loss or memory warnings in testing | Smaller textures, autosave each encounter, fewer animations loaded |
| Download too big for portals | Medium | Medium | Build passes 20 MB | Optimised export template, compressed textures, trimmed animations |
| Wind-ups are always dodged | High | Medium | Under 1 in 3 lands | Wider areas, combos with Root, AI that values wind-ups when the boss is pinned |
| Scope creep into version 1 | High | High | Work starts on a second boss before the MVP playtest | The cut list in the systems document, and the roadmap gates below |
| Momentum dips mid-project | Medium | High | No playable build for two weeks | Keep each build-order step small enough to finish in a few sessions |

## Open questions

These are decisions this document proposed but did not settle. None blocks the MVP's rules work; the first three shape the look and feel and should be settled before art starts.

- [ ] Tone: is wry villainy with a Guild framing the right voice, or should it be played straight?
- [ ] Is the boss a skeleton mage, or a living sorcerer? The skeleton fits the free KayKit pack; a living one would need a different model.
- [ ] Do the heroes have names, or only class titles?
- [ ] Meta-progression: is Infamy with breadth-only unlocks the direction, or should there be some permanent power?
- [ ] Ads or no ads, if the game goes to a portal?
- [ ] Second boss: Warlord first, as proposed, or Necromancer?
- [ ] Does the layout in the lair section hold up in the grey-box, or does the board need to change size?

## Sources

- [MVP Systems & Architecture](https://claude.ai/artifact/QuaAxYM4rgzFdekPaVzpVq), the companion design and implementation document
- [Legend of Keepers on Steam](https://store.steampowered.com/app/978520)
- [Rogue Lords launch coverage, PC Gamer](https://www.pcgamer.com/rogue-lords-a-roguelike-where-you-play-the-devil-is-out-now)
- [Iratus: Lord of the Dead preview, PC Gamer](https://www.pcgamer.com/au/iratus-lord-of-the-dead-is-like-darkest-dungeon-except-youre-the-bad-guy)
- [Into the Breach review, Kotaku](https://kotaku.com/into-the-breach-the-kotaku-review-1823365331)
- [Poki deal types](https://sdk.poki.com/deals)
- [How to get your game on Poki, Cinevva](https://app.cinevva.com/guides/publish-game-poki)
- [Web exclusivity across portals, Playgama](https://playgama.com/blog/business-faqs/should-i-go-exclusive-with-one-web/)
- [CrazyGames technical requirements](https://docs.crazygames.com/requirements/technical/)
