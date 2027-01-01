# The final visual check

Stage 12. One pass, in this order, on the signed builds from stage 11. **Look, record, move on. Fix nothing.**

## Rules

1. Tag the commit under test `visual-check-build`. No source file changes until the record is complete. The stage test compares the two.
2. Take each shot once. Retake it once only if the file is blank or shows the wrong window.
3. Three minutes a shot. If it cannot be taken, write `NOT RUN` and the exact reason, then go to the next.
4. Open every image and answer from the image, never from the code or from memory.
5. Answer all eight questions and the shot's own question with `PASS` or `FAIL`. No "mostly". In doubt, `FAIL`.
6. A `FAIL` needs a note of 20 words or fewer: what is wrong and where. No cause and no fix.
7. No second pass, no reruns after a failure, no opinions from other agents.
8. When the last row is filled, list the failures in `Findings.md`, most serious first, and stop.

## Setup, once

| Item | Fixed value |
|---|---|
| Content | The real app and host, with real agents working in a small sample project called Harbour, made for this check. The Scene column says what the threads are doing. Remove the project and its threads afterwards |
| Mac window | 1280 × 800 points, unless the row says otherwise |
| Mac capture | `screencapture -x -o -l <window id>` on the signed app |
| iPhone and iPad | Drew's own devices through Glassport, app installed from stage 11, connected to this Mac |
| Linux | The real host in a plain container. Terminal text saved as `.txt`, 100 columns |
| System | Default text size, no accessibility settings, unless the row says otherwise. Restore afterwards |
| Files | `Documentation/VisualRecord/<shot>.png` |

## The eight questions, for every shot

| | Question |
|---|---|
| Q1 | Is all text whole, with nothing clipped, overlapped or cut to an unreadable stub? |
| Q2 | Do edges, baselines and gaps line up with their neighbours? |
| Q3 | Is there at most one primary action? |
| Q4 | Does only the thread waiting on a person draw attention? |
| Q5 | Can every state be told without colour? |
| Q6 | Is text easy to read against its ground? |
| Q7 | Does every button and menu item say what it does, with none marked OK, Yes, More or Advanced? |
| Q8 | Does it look like Recluse: charcoal ground, bone text, PoiseKit parts, no stock control out of place? |

For Linux text, answer Q1, Q2, Q4, Q5 and Q7. Write `N/A` for the rest.

## The 40 shots

What each scene means, with real threads:

| Scene | Made by |
|---|---|
| empty | A fresh start: no computer on a phone, no threads on a computer |
| six-threads | Six threads in Harbour: one waiting for an answer, one working, one stopped, one settled, two ready |
| waiting-approval | An agent set to ask first, told to run a command |
| waiting-question | An agent told to ask which of three choices to use |
| working | An agent in the middle of a long task |
| stopped | A turn that failed or was stopped |
| changes | A finished turn that edited files |
| long-thread | A long answer with code and a table |
| pairing | A new device asking to connect |
| offline | The same threads with the host stopped |

### Mac: 18

| Shot | Scene | Reach it by | Its own question |
|---|---|---|---|
| M01 | empty | First launch | Can a new person start or skip from this screen alone? |
| M02 | empty | Skip first run | Is the message box ready, with no wall of text? |
| M03 | six-threads | Launch | Can the waiting thread be found in one glance? |
| M04 | six-threads | Collapse the sidebar | Does the thread use the space, with a clear way to bring the sidebar back? |
| M05 | six-threads | Search "harbour" | Are only matches shown, with the search easy to clear? |
| M06 | six-threads | Open Settled | Are finished threads quieter, and can one be reopened? |
| M07 | waiting-approval | Open the thread | Are the exact command, folder, Allow and Decline all visible? |
| M08 | waiting-question | Open the thread | Are the question and every choice visible? |
| M09 | working | Open the thread | Is it clear that work goes on, without a spinner? |
| M10 | working | Type and send a second message | Is the queued message marked, with Send now and Remove? |
| M11 | stopped | Open the thread | Does it say what failed and offer a next step? |
| M12 | changes | Open Changes | Can added and removed lines be told apart in grey? |
| M13 | changes | Choose Undo Turn | Does it name the files and say what happens? |
| M14 | long-thread | Scroll to the middle | Is the reading column comfortable, with code and tables whole? |
| M15 | six-threads | Open the agent picker | Are agent, model, effort and permission all here, one level deep? |
| M16 | six-threads | Open Settings | Are there eight controls in three sections, with Reset? |
| M17 | pairing | Launch | Does it name the device asking, say what allowing means, and offer Allow and Decline? |
| M18 | six-threads | Window at 760 × 560, largest text | Is every control still reachable? |

### iPad: 8

| Shot | Scene | Reach it by | Its own question |
|---|---|---|---|
| T01 | six-threads | Landscape | Do sidebar and thread sit side by side? |
| T02 | six-threads | Portrait | Can the sidebar be opened and closed? |
| T03 | waiting-approval | Landscape | Are Allow and Decline large enough for a thumb? |
| T04 | changes | Landscape, Changes open | Do thread and changes both stay readable? |
| T05 | changes | Portrait, Changes open | Is there an obvious way back to the thread? |
| T06 | working | Landscape, keyboard up | Is the message box above the keyboard? |
| T07 | six-threads | Settings | Does it name the computer being changed? |
| T08 | offline | Landscape | Does it name the missing computer and keep threads readable? |

### iPhone: 10

| Shot | Scene | Reach it by | Its own question |
|---|---|---|---|
| P01 | empty | First launch | Is Connect a Computer the only choice, with no practice content? |
| P02 | empty | Choose Connect a Computer | Is the computer listed with one Connect button, with typing its address as the other way? |
| P03 | six-threads | Launch | Can the waiting thread be found in one glance? |
| P04 | waiting-approval | Open the thread | Are the command and both answers visible without scrolling? |
| P05 | waiting-question | Open the thread | Are all choices visible or plainly scrollable? |
| P06 | working | Keyboard up | Are the message box and last reply both visible? |
| P07 | changes | Open Changes | Can long lines be read? |
| P08 | six-threads | Settings | Are only settings that work on a phone shown? |
| P09 | offline | Launch | Does it say what is unreachable and offer Try Again? |
| P10 | six-threads | Largest system text | Can every thread still be read and opened? |

### Linux: 4

| Shot | Scene | Command | Its own question |
|---|---|---|---|
| L01 | six-threads | `understory threads` | Is the waiting thread first and marked with a word? |
| L02 | waiting-approval | `understory show <thread>` | Is the exact command to answer it printed? |
| L03 | empty | `understory allow` | Does it say what to press on the device and which address to type? |
| L04 | empty | `understory doctor` | Does each line say what is right, or what to do? |

## The record

`Documentation/VisualRecord/Record.tsv`, one row per shot:

`Shot · File · SHA-256 · Build · Q1 · Q2 · Q3 · Q4 · Q5 · Q6 · Q7 · Q8 · Own question · Note`
