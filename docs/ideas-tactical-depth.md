# Ideas: more tactical and strategic depth

**Status: shelved** (December 2026). These are ideas from a brainstorm, not decisions. Nothing here
is built, and none of it should start without a fresh look at the game as it stands then.

## Why this came up

Playtesting felt short on tactical depth. Two rules changes were tried first:

- Every step costs 1 AP, for the boss and the heroes (commit `6f7370c`). Fights got longer and
  wind-ups mattered more.
- Heroes get 5 AP a turn instead of 4 (commit `33332f0`). That let most heroes attack twice a
  turn, and in the simulator the boss lost both final fights every time.

Both commit messages hold the simulator numbers. Most ideas below shift that balance, so each
needs a simulator run (`godot --headless -s tools/sim.gd -- --battles 40`) as it goes in.

One limit to keep in mind: the hero AI scores one action at a time and cannot plan a whole turn
(see `DECISIONS_TO_REVIEW.md`, "Heroes wind up more often"). Some of the shallow feel may come
from an opponent that rarely punishes mistakes, not from the rules.

## What the design docs already plan

From the Game Design Document and the MVP Systems & Architecture document:

| Planned | Where it's described | Stage |
| --- | --- | --- |
| An optional elite fight between fights 3 and 4, paying two upgrade picks | GDD, encounters | Version 1 |
| Infamy between runs, buying variety (upgrades, hero classes, alternate spells, bosses), no raw power | GDD, progression | Version 1 |
| Heat levels: optional harder runs, like Slay the Spire's ascension | GDD, progression | Version 1 |
| New heroes: Rogue and Battlemage | GDD, content scope | Version 1 |
| About 10 veteran traits and about 35 upgrades | GDD, content scope | Version 1 |
| Hazards: spike floors, a collapsing pillar, a brazier that burns nearby tiles | GDD, the lair | Version 1 |
| A second room | GDD, content scope | Version 1 |
| Second boss: the Warlord (2×2, knockback chains), then the Necromancer and the Trapmaster | GDD, later archetypes | Version 1 and later |
| Branching routes, one room per boss | GDD, content scope | Later |

The GDD's top risk is "One boss feels solved by run 5". Its answer is more build-changing
upgrades and more veteran traits.

## Ideas for a fight

1. **Heroes with other goals than killing the boss.** A Rogue goes for the hoard chest and runs
   for the door; if it escapes, the boss loses an upgrade pick. A Cleric might bless the throne to
   weaken the boss. The boss must choose which problem to deal with, not just whom to kill.
   Probably the biggest single gain in depth, and a natural home for the planned Rogue.
2. **Bodies block sight.** Units don't block sight now. If they did, the Knight would shield the
   Ranger, the boss could hide behind a hero, and Force Wave would open firing lines. A small
   change to `Grid.has_sight`, but it touches every ranged decision and the AI's scoring.
3. **Boss wind-ups that herd heroes.** A big telegraphed boss spell, for example a Meteor on a
   3×3 area that lands next boss turn. The AI flees the marked tiles, and the player places them so
   heroes flee into each other, a wall or Fireball range. This turns the AI's predictability into
   a tool.
4. **Board combos.** Fire and frost make steam that blocks sight. Frost makes floor icy, so a
   pushed hero slides further. Pushing a hero into burning ground sets it on fire. Ground effects
   and pushes already exist; this adds interactions between them, Into the Breach style.
5. **Room controls the boss can use.** Drop the portcullis to cut off heroes still coming in,
   topple a cracked pillar onto them, kick over a brazier. Each works once per fight, so the
   room becomes a second, limited set of moves. Overlaps the planned hazards and the Trapmaster.
6. **Heroes that work as pairs.** The Knight takes hits for an adjacent ally. Prayer heals more
   when the party is bunched. A Ranger can shoot at anything another hero can see. Splitting the
   party then pays off, which makes pushes and Frost Nova more valuable.
7. **Morale.** When a hero sees an ally die or gets slammed hard, it becomes Shaken: −1 AP, or
   it flees next turn. Kill order matters beyond health, and it fits the wry tone ("The Cleric
   has remembered a prior engagement").
8. **Changing the turn order.** A spell that pushes a hero later in the round, or a Haste that
   takes the next slot. When units act becomes as important as where they stand.
9. **Borrowing AP from next turn.** Spend up to 2 AP not yet earned and start next turn with
   that much less. Each turn becomes a choice between a big turn now and a safe one later.
10. **Souls from the dead.** A fallen hero leaves a soul on its tile. Stepping onto it restores
    health or AP, but it usually lies in the middle of the party. Leads towards the Necromancer.

## Ideas for a run

11. **Steal spells from heroes you kill.** Killing a Knight offers a corrupted Taunt, killing a
    Cleric offers Dark Mend. Who the boss kills decides what it can learn, which serves pillar 3
    ("every pick changes the plan").
12. **Nemesis.** A hero that flees (see idea 7) returns in a later fight as a veteran with a
    grudge trait that counters how the boss beat it. "Sir Aldric is back from medical leave and
    brought a bigger shield." Finishing heroes off versus letting them run becomes a choice.
13. **Choose the next fight.** After each fight the Guild posts two or three parties, each with a
    different reward: an upgrade from one build, a bigger heal, gold. Seeing what comes next turns
    upgrade picks into counter-picks. A cheap version of the planned branching routes.
14. **The hoard as currency.** Replace the automatic 30% heal with gold earned in fights, spent
    on healing, repairing the room, an extra reroll of the upgrade choices, or bribing the Guild
    for an easier party. Staying healthy and getting stronger become a real trade-off.
15. **The room carries its damage.** Pillars cracked by slams stay cracked into the next fight,
    and gold (idea 14) repairs or reinforces them. The lair becomes something to look after over
    a run.
16. **Deals with a downside.** Strong upgrades with a real cost: Blood Magic (pay health when out
    of AP), Glass Tower (+2 AP, but every hit on the boss deals +1). The rule-breaking fantasy that
    Rogue Lords does well.

## Suggested order, if picked up again

- **Cheapest to learn from:** idea 2 (bodies block sight) and idea 13 (choose the next fight).
  Each is small and tests one half of the problem: tactics, then strategy.
- **Biggest change to what a turn is about:** idea 1 (heroes with other goals) together with
  idea 7 (morale).
- **Best fit with what's built:** idea 3 (herding wind-ups) and idea 4 (board combos), which build
  on pushes, wind-ups and burning ground.
- **Alongside any of them:** whole-turn planning for the hero AI, so heroes punish mistakes.
