# Poise · The maths for each kind of game

December 22, 2026 · Applies to every Recluse Studio game

[Play worth another turn](PLAY.md) covers what every game needs. This page adds what each kind of game needs, with the arithmetic that checks it. `poise play` reads the numbers from the game's own balance test and fails the game when they do not work.

Set `kind` in `poise.play.json`. Add `mixes` when a game is more than one kind. An endless runner is `"kind": "platformer", "mixes": ["arcade"]`, and both sections apply. A story game has no section here unless it mixes in another kind.

## Every game with levels

- **DC-1 Climb without cliffs.** Difficulty is the share of tries that an imperfect player fails. It may rise by at most 25 points from one level to the next, and the last third of the game is at least as hard as the first. Teaching levels count, because the step out of teaching is where a cliff hurts most. A planned jump, such as a finale, says why in `spikeBecause`. `PLAY_CURVE`

The imperfect player makes a random legal move half the time and its best simple move otherwise. In an action game it plays the right input with human timing error. It tries each level at least 100 times.

`difficulty = 1 − wins ÷ tries`

When this player fails almost every try, the measure is full and can no longer tell hard levels apart. Give it more skill, such as guessing one move in four, and use the same player for every level.

Do not use the length of the solution as difficulty. It was a good guide in Rush Hour and a poor one in Sokoban.

## Platformers

- **PF-1 Build the jump from its height and its time.** Choose how high the jump goes and how long it takes to get there. Gravity and launch speed follow from those two. Measure the running game, and keep it within 5% of the design. `PLAY_JUMP`
- **PF-2 Leave room in every gap.** A required gap uses at most 85% of the distance the jump can carry. A required climb uses at most 90% of its height. `PLAY_JUMP`
- **PF-3 Forgive a near miss.** Accept a jump pressed at least 80 ms after leaving a ledge, and at least 80 ms before landing. `PLAY_JUMP`
- **PF-4 Show the landing before the leap.** The player never jumps to a place that is off the screen. `PLAY_JUMP`

`gravity = 2 × height ÷ time to top²`

`launch speed = 2 × height ÷ time to top`

`reach = run speed × (time to top + fall time × √((height − rise) ÷ height))`

*Example.* A jump 4 tiles high takes 0.4 s to rise and 0.3 s to fall, at 6 tiles a second. Gravity on the way up is 2 × 4 ÷ 0.16 = 50 tiles per second squared. On level ground the jump reaches 6 × 0.7 = 4.2 tiles, so the widest fair gap is 4.2 × 0.85 = 3.57 tiles. To a ledge 3 tiles up it reaches 6 × 0.55 = 3.3.

## Puzzles

- **PZ-1 Make the answer worth finding.** After the teaching levels, a level resists at least 3 bits of guessing. That is one lucky run in eight. `PLAY_DEPTH`
- **PZ-2 Do not let half-guessing win.** The imperfect player wins less than half the time, even at the generous end of the measurement. `PLAY_DEPTH`
- **PZ-3 Give each level an idea.** Write down the one thing the player has to realise. Two neighbouring levels never share it. The agent checks this one by playing.

`depth = sum over the turns of log₂(legal moves ÷ moves that still lead to a solution)`

*Example.* Three turns offer 8 moves with 2 good, 6 with 6 good, and 4 with 1 good. That is 2 + 0 + 2 = 4 bits. The middle turn adds nothing, because every move works. It is a place to cut or to deepen.

When no exact solver exists, record `randomPlayer` instead. Its depth is `−log₂(win rate)`, taken at the generous end of the measurement.

## Action, arcade and rhythm

- **AC-1 Warn before it is too late to answer.** Every threat is visible or audible for longer than it takes to see it, choose an answer and carry it out. In a rhythm game the approaching cue is the warning. `PLAY_WARNING`
- **AC-2 Let an imperfect player through.** A player with human timing errors finishes every level at least sometimes. `PLAY_WARNING`

`warning needed = 350 + 150 × log₂(number of answers) + screen delay + time to move, in milliseconds`

*Example.* An owl can be answered in 4 ways. The screen takes 50 ms and the dodge 200 ms. The warning must last 350 + 300 + 50 + 200 = 900 ms.

## Strategy and simulation

- **SG-1 Let no plan be best everywhere.** Play every plan in every situation and record how often it wins. No plan is as good as all the others in all of them. `PLAY_DOMINANT`
- **SG-2 Give every plan its moment.** If another plan does at least as well everywhere and better somewhere, nobody should ever choose this one. Give it a situation of its own, or put its strength where the other is weak. `PLAY_DOMINANT`
- **SG-3 Keep opponents guessing.** When two sides choose at once, there is no single pair of plans that both would settle on. Otherwise every match plays the same. Set `opposed` to true. `PLAY_DOMINANT`

`settled when: the best of each plan's worst results = the lowest ceiling the other side can hold you to`

*Example.*

| Win rate | against rock | against paper | against scissors |
| --- | --- | --- | --- |
| Rock | 0.5 | 0 | 1 |
| Paper | 1 | 0.5 | 0 |
| Scissors | 0 | 1 | 0.5 |

Each plan's worst result is 0. The other side can hold you to no less than 1 with a single plan. The two are far apart, so nothing settles and every plan has its moment. Game theory calls the settled case a saddle point.

## The limits and where they come from

| Limit | Value | Basis |
| --- | --- | --- |
| `tries` | 100 | Gives a win rate to within about 10 points. The check uses the 95% range, so more tries can only help. |
| `depthBits` | 3 | Studio setting. |
| `imperfectWinMax` | 0.5 | Studio setting. |
| `spike` | 0.25 | Studio setting. |
| `gapShare` | 0.85 | Studio setting. |
| `riseShare` | 0.9 | Studio setting. |
| `jumpError` | 0.05 | Studio setting. |
| `graceMs` | 80 | Studio setting. *Celeste* allows 100 ms after leaving a ledge. |
| `bufferMs` | 80 | Studio setting. |
| `reactionMs` | 350 | The average was 231 ms in 1,469 adults. 350 leaves room for slower people. |
| `choiceMs` | 150 | The usual textbook figure for each doubling of the answers. It varies by task. |
| `tie` | 0.02 | Studio setting. Smaller differences count as equal. |

A studio setting is a starting point, not a finding. Change it in `spec/play.json` for every game at once, never for one game that fails.

## What the game's test writes

These sit in the balance results file beside `solvedWithShippedControls` and `lazyPlans`.

| Kind | In each level | For the whole game |
| --- | --- | --- |
| Every game | `imperfectPlayer`: `wins`, `tries` | |
| Platformer | `gaps`: `width`, `rise`, `landingVisible` | `jump`: `height`, `apexMs`, `fallMs`, `runSpeed`, `measuredHeight`, `measuredApexMs`, `graceMs`, `bufferMs` |
| Puzzle | `turns`: `moves`, `good`, or `randomPlayer`: `wins`, `tries` | |
| Action | `threats`: `name`, `warningMs`, `choices`, `moveMs`, `latencyMs` | |
| Strategy | | `matchups`: `opposed`, `situations`, `plans` |

In Swift, fill in `PoisePlayBalance`, `PoisePlayJump` and `PoisePlayMatchups`, and write them with `PoisePlayBalance.results`.

Passing the maths shows that a game is fair, deep enough to resist guessing and free of a plan that always wins. It does not show that the game is a pleasure. Stage 9 of the checklist covers the look of it.
