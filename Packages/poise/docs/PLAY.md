# Poise · Play worth another turn

December 22, 2026 · Applies to every Recluse Studio game

Poise has always looked after the frame around an activity. A game can satisfy every one of those rules and still be dull, confusing or pointless. This standard covers the play itself. It sits beside the [design standard](../UNIFIED_SPEC.md) and the [orientation and corner control standard](ORIENTATION_AND_STORY.md). The evidence, its weight and its limits are in the repository’s research dossier (`research/research/2026-12-22-play-presentation-and-player-experience.md`).

## Where these rules come from

The design standard has six principles, each with a reading for tools and a reading for games. These rules are the game reading. The largest difference is effort. A tool removes decisions. A game keeps the decision and removes everything around it that is hard for no reason, such as the controls, the wording and the waiting.

The rules live in `spec/play.json`. `poise play` enforces them, and the checklist is written from them, so the three cannot drift apart.

## Calm is not empty

Poise keeps its philosophy. The player sets the pace. Nothing unrelated asks for attention. Every move can be inspected, and there is a way back.

Calm describes how a game treats a person's attention. It does not mean a quiet game has no stakes, no answer to a win, or no words. A puzzle can sit perfectly still and be hard to put down.

## The rules

### The decision

- **PL-1 Give every turn a real choice.** At least two moves should look reasonable, and each should cost something the player cares about. If one move is always best, change the rule or remove the choice.
- **PL-2 Do not let a lazy plan win.** Write down the ways to play without thinking: always take the biggest gain, always take the cheapest, use only one tool. After the teaching levels, none of them should win. Teaching levels may be easy, and are marked as teaching.
- **PL-3 Show the consequence before the commitment.** The player sees what a move will do and what it costs. Anything uncertain is shown before the choice. Chance never quietly overturns a good plan afterwards.
- **PL-4 Always leave a way through.** Every level is proved solvable with the controls the player has. Judge difficulty by how simulated or real players do, not by the length of the solution.

### What the player can see

- **PL-5 State the goal first.** Before the first move, the goal is visible in the scene and in one plain sentence. It can be read again at any time.
- **PL-6 Keep the state in view.** One quiet status line gives what is left to spend and how far along the player is. A second line gives the most useful thing to know now. Put a fact where it is used: a route on the ground, a range around its lamp, a total in the status line.
- **PL-7 Give every asset a job.** Each creature, prop, sound and animation shows a state, a consequence, a place or a mood. If it looks like it matters, it does. If it cannot be given a job, record it under `unused` and leave it where it is. Never redraw or delete it to satisfy this rule.
- **PL-14 Make every word earn its place.** Try to show it first, with place, light, movement or the object itself. Add words only where someone would still have to guess. The goal, a number, a rule, a cause of failure and what a control does now usually need them. Greetings, headings, captions that repeat the picture and praise do not.

### The answer

- **PL-8 Answer in proportion.** An ordinary move gets a small, immediate answer. Solving something hard gets a larger one, in the world of the game. The interface stays quiet. A win that changes nothing on screen is a fault, and so is an effect that covers the thing it celebrates.
- **PL-9 Make a loss teach.** Point to the place where it went wrong and name the cause in one sentence the player can act on. Keep their arrangement. Offer another try in one action. Never replay a long stretch as a penalty.

### Learning

- **PL-10 Teach at the point of use.** One new rule at a time, when it is first needed, with a few words beside the thing itself and a picture of the action. Leave the other controls working. Bring the rule back later, combined with an earlier one. A game that can be learned by trying it needs very little of this.
- **PL-11 Make help specific.** Help is asked for. It speaks about the board as it stands now and names a next step. "Look more carefully" is not help.

### The session

- **PL-12 Let extra goals serve the main one.** Anything optional should make the main puzzle richer. Remove collectables and side targets that pull away from it.
- **PL-13 Make each level an ending.** The player can stop there and lose nothing. No streaks, no daily penalty, no countdown to return.

## Words the player reads

| Line | Most words | Example |
| --- | --- | --- |
| Goal | 14 | Light every path home before dusk. |
| Status | 14 | Oil 9 of 17 · Paths lit 1 of 2 |
| Guidance | 14 | The east path is dark at the pond. |
| Action on the control | 3 | Hang lantern |
| Lesson caption | 8 | Tap to hang a lantern here. |
| Screen, all text at once | 30 | Status, guidance, control words and any other text together. |
| Cause of a loss | 14 | The hedgehog stopped where the path went dark. |

No exclamation marks. A lesson caption goes when its lesson is learned. The goal, the status and the action never go.

## One standard, different kinds of game

| Kind | What changes |
| --- | --- |
| Puzzle, strategy, simulation | The decision is what to do. A lazy plan is a simple rule followed blindly. The board waits for as long as the player likes. |
| Action, arcade, rhythm | The decision is when and where. A lazy plan is holding one direction, pressing at random or standing still. Show danger early enough to answer it. Keep words to moments when the hands are free, except the control’s own. |
| Run-based games | A run may start over, because that is the game. Say so before the run begins and record why in `startsOverBecause`. The next run still starts in one action. |
| Story games | Loss may not exist. Record why in `cannotLose`. A game using the shared wordless RPG language may keep its scenes free of words. The goal is still shown in the scene and can be read on request, and it must be clear from the scene itself. |

Platformers, puzzles, action games and strategy games each have further rules with their own arithmetic in [The maths for each kind of game](PLAY_GENRES.md).

No kind is excused from a goal the player knows, a choice worth making, a visible consequence or a good place to stop.

## How it is enforced

| Rule | A script fails the game when | Code |
| --- | --- | --- |
| Record | There is no play record, or it is unfinished | `PLAY_RECORD_MISSING`, `PLAY_RECORD_INVALID` |
| PL-1 | The choice in a turn, or its cost, cannot be stated | `PLAY_DECISION` |
| PL-2 | A lazy plan wins a level after teaching, or was never tried | `PLAY_LAZY_PLAN` |
| PL-2, PL-4 | The rules or levels changed since the balance was measured | `PLAY_STALE_BALANCE` |
| PL-3 | What shows before a move is not stated | `PLAY_PREVIEW` |
| PL-4 | A level was not finished with the shipped controls | `PLAY_UNSOLVED` |
| PL-5, PL-6 | The goal, status or guidance is missing, long or loud | `PLAY_WORDS` |
| PL-7 | A shipped picture or sound has no job and is not listed as unused | `PLAY_ASSET_JOB` |
| PL-8 | A win changes nothing in the world | `PLAY_WIN` |
| PL-9 | A loss has no cause or place, loses the arrangement or takes more than one action to retry | `PLAY_LOSS` |
| PL-10 | A level teaches two rules, or a rule never returns | `PLAY_LESSON` |
| PL-11 | Help does not read the current board | `PLAY_HELP` |
| PL-12 | An extra goal does not serve the main one | `PLAY_EXTRA` |
| PL-13 | The game counts streaks, punishes leaving or calls the player back | `PLAY_SESSION` |
| PL-14 | A line of text has no reason to be there, or too many words are in view at once | `PLAY_TEXT` |
| CC-6, CC-9, CC-10 | The control has no words, is not permanent, needs the board touched or has a gesture with no plain alternative | `PLAY_CONTROL` |
| PL-2 to PL-6, PL-9, PL-10, CC-9, CC-10 | No existing test is cited for the claim | `PLAY_PROOF` |

```sh
poise play path/to/game --init      # Write poise.play.json to fill in
poise play path/to/game --stamp     # After the game's balance test, tie the results to these rules
poise play path/to/game --check     # Every rule. Exits 1 until all of them pass
```

The game’s own test plays every level and writes the balance results as `{"levels": [{"level", "isTeaching", "solvedWithShippedControls", "lazyPlans": {"plan": won}}]}`. In Swift, `PoisePlayBalance.results` writes that file. `poise audit` runs the same rules on any game, and `poise checklist` adds a ninth stage that the agent completes by running the game.

The record is a set of claims. The script checks that they are complete, that the results belong to the current rules and that the cited tests exist. It does not run those tests or watch the game. The agent runs them, plays the game and looks at the screen. No step waits for a person to test, answer or approve.

## What a check proves

| Check | Proves | Does not prove |
| --- | --- | --- |
| A solver finishes every level using only the shipped controls | It can be finished | That it is enjoyable |
| Lazy players attempt every level after teaching | No thoughtless plan wins | That the choices are interesting |
| `PoisePlayTurn`, `PoisePlayOutcome` and `PoisePlayBalance` report no `problems` in the app's tests | The words, the cause of a loss and the balance record are present | That anyone understood them |
| An agent plays from a fresh install and looks at every screen | The goal, the state, the loss and the next step are visible and true | That everyone will enjoy it |

These checks decide whether a game is finished. If feedback from a player arrives, use it to improve the game. Never wait for it, and never describe an agent’s run as a player’s opinion.

Do not use time played, return rate or session length as a goal.

## Ship checklist

- [ ] `poise play --check` exits 0, and Stage 9 of the generated checklist is complete with evidence.
- [ ] **PL-1 / PL-2** Each level after teaching offers a real choice, and every written lazy plan fails.
- [ ] **PL-3 / PL-4** Consequences show before commitment. Every level is solved with the shipped controls.
- [ ] **PL-5 / PL-6** Goal, progress and what is left are readable in the first frame and at any time after.
- [ ] **PL-7** Every asset has a job, or is listed as unused and left alone.
- [ ] **PL-14** Every line of text says something showing could not. Nothing repeats what the screen already shows.
- [ ] **PL-8 / PL-9** Wins are answered in the world. Losses show where and why, and keep the arrangement.
- [ ] **PL-10 / PL-11** Rules are taught where they are used, with no locked controls. Help is about the current board.
- [ ] The section for this kind of game in [PLAY_GENRES.md](PLAY_GENRES.md) passes.
- [ ] **PL-12 / PL-13** Extra goals serve the main one. Every level is a good place to stop.
