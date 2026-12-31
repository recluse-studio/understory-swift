# Trimming Understory before the rewrite

Poise 3.1.0's information and feature density checks, run on 30 December 2026 against Understory `96ee2647067`. These are stages 1, 5 and 6 of the [Poise checklist](https://github.com/recluse-studio/poise/blob/main/docs/AUDIT_CHECKLIST.md) and the six rules in its information budget. The other checklist stages judge a built app, so they run in stages 10 and 12 of the plan.

## Result

| | Today | Swift app | Evidence |
|---|---:|---:|---|
| Numbered features | 97, with 28 already retired | 12 kept, 22 folded in, 35 cut | [Features.tsv](Features.tsv) |
| Named settings | 156 | 9 | [Settings.tsv](Settings.tsv) |
| Settings pages | 28 routes | 1 page, 3 sections | `poise budget` |
| Largest menu | 32 entries (thread actions) | 6 | `poise budget` |
| Agents | 7 | 4 | Installed on this Mac |
| Source lines, without tests or generated code | about 1.28 million | about 10,000, an estimate | `git ls-files` |

## Stage 1: inventory

- `poise checklist` found 2,445 named interface items in the web app. That is a static count of code names, not screens.
- The product's own numbered inventory has 97 features and an earlier review lists 156 named settings. Every one of both has a decision in the two tables.

## Stage 5: menus and feature density

- `poise budget` flagged the thread menu (32), browser preview menu (12), panel tabs (10), and file path menu (8) as the heaviest.
- **Real use.** Drew's own install holds no threads, projects, workflows, scheduled tasks or linked computers. It cannot show which features matter, but it does show that nothing needs importing.
- **Agents.** `claude`, `codex`, `agy` and `opencode` are installed. `pi`, `muse` and the Grok Build tool are not.
- **Kept menus.** Thread: Rename, Pin, Settle, Open in New Window, Open in Terminal, Delete. No submenus.

## Stage 6: settings

- `poise budget` counted 151 controls over 28 pages, and 4 pages with no way to reset.
- 10 of the 156 entries become the 9 controls (two auto-settle entries merge). 25 move beside the work, 27 belong to macOS or iOS, 38 become one fixed default, and 56 go with their feature.

| New threads | Devices | Attention |
|---|---|---|
| Agent | Allow other devices | Notify when a thread needs me |
| Permission | Pair a device | Settle finished threads after |
| Work in | Paired devices | Keep this Mac awake while agents work |

Below them: Reset to Defaults, and How It Works.

## The six rules

1. **Default first.** 38 settings became defaults.
2. **Two layers at most.** One settings page, no submenus.
3. **Frequent controls beside the work.** Agent, model, effort and permission sit in the message box.
4. **No silent remote effects.** Every thread names its computer. Settings name the computer they change.
5. **Every feature pays rent.** A feature stayed if supervising agents fails without it. It folded if the system or a neighbouring feature already does it. Otherwise it went.
6. **Keep real access.** Text size, contrast, motion, VoiceOver, dictation and speech come from the system. No usage data is collected, so there is nothing to opt out of.

## What a person will notice missing

- The web app, and a window on Linux.
- The built-in terminal, browser, file editor and phone simulators. Each opens the real thing instead.
- Workflows, scheduled tasks, Issues with Linear, voice, 1Password, the MCP server and the usage dashboard.
- Cursor, Grok Build, Pi and Muse Code.
- Forking, snoozing, saved views and moving a thread between computers.
- The Light appearance. PoiseKit 3.1.0 has one screen palette, and it is dark.

## Limits of this check

Decisions come from source, the earlier 15 December review and this Mac's setup. No usage study was run, and today's app was not walked again on screen.
