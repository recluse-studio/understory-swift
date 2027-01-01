# Understory for Swift: implementation plan

12 stages. One test each. No approvals, reviews or questions inside the plan. All checks are programmatic until stage 12, which looks at the finished app once and records what it sees.

Written 30 December 2026 against Understory `96ee2647067`. Scope comes from [Density](Documentation/Density.md), folders from [Architecture](Documentation/Architecture.md), code rules from [AGENTS.md](AGENTS.md).

## Status

| Stage | Group | Result | State |
|---|---|---|---|
| 1 | Foundation | The packages exist and the code standard enforces itself | Done, 30 December 2026. All five packages build; 0 breaks; seven kinds of bad file rejected |
| 2 | Foundation | A thread survives a crash | Done, 30 December 2026. 499 of 499 whole events replay; the torn one is set aside |
| 3 | Foundation | A paired device follows a thread; a stranger cannot | Done, 30 December 2026. 61 of 61 events once and in order over both lines; declined device, wrong certificate and removed device refused |
| 4 | Agents | Claude Code runs a turn | Done, 30 December 2026. The recorded turn matches event for event; answers reach the program; stopping ends its helpers too |
| 5 | Agents | Codex, Antigravity and OpenCode run the same turn | Done, 30 December 2026. Four agents tell one story; Codex declares it cannot wait on questions; real programs accepted every message |
| 6 | Work | Each thread has its own folder, its changes and Undo | Done, 30 December 2026. Every byte restored; project files, index and branches unchanged; undo refuses when a file changed later |
| 7 | Work | Six threads run together and only the waiting one asks | Done, 30 December 2026. Six threads end as expected; queue in order; one answer wins; 8 notices for 8 requests; nothing sent twice after a restart |
| 8 | Work | The host runs by itself on Mac and Linux | Done, 30 December 2026. Same printed thread on Mac and Linux; a second host is refused by process number; nothing left running; static ARM64 and x86-64 Linux programs built |
| 9 | App | A thread can be run start to finish in the Mac app | Done, 30 December 2026. Keyboard and buttons reach the same thread, seven runs in a row; Return never approves; drafts survive another thread and a closed window; every button has a name |
| 10 | App | Changes, settings, pairing and first run are finished | Done, 30 December 2026. 23 surfaces at three sizes: no contract problems, nothing clipped, every button full size; Poise audit passes on this app's own code |
| 11 | App | Signed builds run on Mac, iPhone, iPad and Linux | Done, 1 January 2027. Build 19: the Mac, App Store and Apple-approved download apps run a real agent thread, both Linux programs answer, and the iPhone and iPad apps open |
| 12 | Look | Every screen is looked at once and recorded | Done, 1 January 2027. 40 pictures and text pages of build 19, each question answered. What it found was fixed in one round afterwards. The pictures show private screens, so they are kept off GitHub |

## How every stage runs

1. Write the stage's test first. Run it and see it fail for the reason given.
2. Do the subtasks in order.
3. Run the test until it passes. Fix the code, never the expectation.
4. Run every earlier stage's test, all packages at once. They must still pass.
5. Set the state to Done with the date, commit and one line of evidence. Commit to `main`, push, start the next stage.

- **One test** means one named test case that follows one story. Do not add others or wrap a suite in one name.
- **Speed.** Tests finish within a minute. They use temporary homes, free ports and scripted agents. No sleeps: wait for the event.
- **No waiting on people.** If something outside the repository is missing, such as a device that is off, write the exact reason in Status, mark the stage Incomplete, and go on to any stage that does not need it. Never call it Done.
- **No new scope.** A feature not marked Keep or Fold in [Features.tsv](Documentation/Features.tsv) is not built.
- **Two real calls only.** Stages 4 and 5 record one short turn per installed agent, on the signed-in subscription. Every test replays those recordings.

---

# Foundation

## Stage 1. The packages exist and the code standard enforces itself

**Test:** `RepositoryStandardTests.everyFileMeetsTheStandard`, in `Tools`.
It reads every file tracked by git and fails with a list of file, line and rule.
**Fails at first because** there is no package and no source.
**Passes when** the five packages build and every tracked file meets the rules.

Subtasks

1. Make `UnderstoryKit`, `UnderstoryHost`, `UnderstoryUI` and `Tools` as Swift packages: Swift 6 mode, macOS 27 and iOS 27. Add PoiseKit with `poise sync Packages --runtime swift`, which puts it in `Packages/PoiseKit`.
2. Make `Understory.xcodeproj` with one app target and synchronized folders, so adding a file never edits the project. Add `Configuration` with bundle ID `studio.recluse.understory`.
3. Write the test's rules:
   - 500 lines fails. Over 300 is listed as a warning.
   - Line 1 is a `//` sentence of five words or more, or line 2 in `Package.swift`.
   - The file name matches a type declared inside it, or is an extension named `Type+Purpose`.
   - No banned name from AGENTS.md. No TODO, `try!` or force unwrap outside tests.
   - Only the file kinds and outside packages allowed in Architecture. No workflow files.
   - `swift format lint --strict` is clean.
4. Give each package one real, small type, so nothing is an empty shell: `ThreadID`, `HostHome`, `ThreadStatusMark`.
5. PoiseKit is exempt from the aim of 300 and from edits. Its hashes must match the Poise lock.

Files: `Tools/Sources/RepositoryStandard/{SourceFile,StandardRule,StandardReport}.swift`

## Stage 2. A thread survives a crash

**Test:** `ThreadLogTests.replayAfterATornWriteLosesOnlyTheTornEvent`
Writes 500 events from a fixed seed across three threads, cuts the last line in half, reopens, and compares the rebuilt threads with the expected ones.
**Fails at first because** `ThreadLog` does not exist.
**Passes when** all 499 whole events replay to the same state, the torn line is set aside in a named file, and the next append works.

Subtasks

1. Define `ThreadEvent`: created, message, reply text, activity, request, answer, turn started, turn ended, queued, settled, renamed, pinned, deleted. Each has a sequence, time and thread.
2. Define `ThreadState` and one pure function that applies an event to it. Five statuses: Waiting, Working, Ready, Stopped, Settled.
3. Write `ThreadLog`, an actor that appends JSON lines to `~/.understory/threads/<id>.jsonl` and syncs to disk at turn boundaries and requests.
4. Join streamed reply text into one event every 100 ms, so a long reply does not write a line per word.
5. Keep unknown event kinds readable, so an older app can open a newer history.
6. Hold project names and folders in `ProjectList`, one small JSON file replaced atomically.

Files: `UnderstoryKit/Threads/{ThreadID,ThreadEvent,ThreadState,ThreadStatus,ThreadLog,ThreadReplay,Project,ProjectList}.swift`

## Stage 3. A paired device follows a thread; a stranger cannot

**Test:** `PairedConnectionTests.onlyAPairedDeviceFollowsAThread`
Starts a real host on a free loopback port. A new device asks, waits, is allowed, follows a thread, drops, reconnects and gets only what it missed. Then a declined device, a wrong certificate and a revoked device each try.
**Fails at first because** there is no host or client.
**Passes when** the paired device holds every event once, in order, and the other three are refused before seeing any thread.

Subtasks

1. Define `HostMessage` and `DeviceMessage`, with a protocol version. A mismatch says which side to update.
2. Serve length-prefixed JSON messages over TLS with swift-nio. No web browser connects, so there is no HTTP or WebSocket layer. Make the host's certificate on first start and keep its key readable by the owner only.
3. Announce the host on the network. Let in the owner's own Tailscale devices at once, and hold every other new device until a person allows it. Changed 30 December 2026: this replaced pairing codes.
4. Give each paired device its own token. Store only its hash on the host, and the token in the iPhone or iPad's data-protection keychain. A Mac app downloaded from the web has none, so it keeps a file only its owner can read.
5. Write `HostConnection` with Network.framework: pin the certificate, reconnect with backoff, resume from the last sequence. Write the NIO client that the command uses.
6. Listen on loopback only, until Allow other devices is on. The Mac app uses a local token file that only its owner can read.
7. Limit a file to 20 MB and any message to 28 MB. Serve a file only if its resolved path is inside that thread's folder.

Files: `UnderstoryKit/Connection/{HostMessage,DeviceMessage,ThreadService,FoundHost,HostConnection,NetworkChannel,PairedComputer,EventBacklog}.swift`, `UnderstoryHost/Serving/{ThreadServer,DeviceSession,FrameCodec,HostCertificate,PairedDevices,WaitingDevices,TailscaleOwner,HostAnnouncement,CommandChannel}.swift`

---

# Agents

## Stage 4. Claude Code runs a turn

**Test:** `ClaudeAgentTests.recordedTurnAsksThenFinishes`
A small stand-in program replays a recorded Claude session. The turn streams a reply, asks to run a command, gets Allow, asks a question, gets an answer, and ends. A second run is stopped half way.
**Fails at first because** there is no agent code.
**Passes when** the events match the expected list, the exact answers reach the program, and stopping leaves no child process.

Subtasks

1. Define `CodingAgent` and `AgentSession`: start, send, steer, answer, stop, and a stream of `AgentEvent`. Each agent declares what it can do. Nothing outside `Agents` checks an agent's name.
2. Write `ChildProcess`: launch, line-by-line output, bounded buffers, and an end that takes the whole process group with it.
3. Take PATH from the login shell. Remove `ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, `GEMINI_API_KEY` and `CODEX_API_KEY` from what agents inherit, so nothing is metered by accident.
4. Record one real turn from `claude -p` with streaming JSON in and out, partial messages, and permission prompts sent to the host. Remove account details and paths from the recording.
5. Write `ClaudeAgent` and `ClaudeWire`: `initialize`, `can_use_tool`, `set_permission_mode`, `interrupt`, and resume by session ID.
6. Map permissions: Ask is `manual`, Auto is `auto`, Full access is `bypassPermissions`. If the running session reports a different mode, show that one.
7. Turn a missing program, a signed-out account and a reached limit into plain messages with the command that fixes them.

Files: `UnderstoryKit/Supervision/{CodingAgent,AgentSession,AgentEvent,AgentAbilities,PermissionChoice}.swift`, `UnderstoryHost/Agents/{ChildProcess,LineReader,ProcessFamily,AgentEnvironment,JSONValue,QuestionRound,ResetTime,ClaudeAgent,ClaudeSession,ClaudeWire,ClaudeEvents}.swift`

## Stage 5. Codex, Antigravity and OpenCode run the same turn

**Test:** `AgentParityTests.everyAgentTellsTheSameStory`
Runs the stage 4 story through three recordings.
**Fails at first because** only Claude is known.
**Passes when** all three give the same ordered story: started, reply, request, answer, finished. Any step an agent cannot do must be missing from its declared abilities, not faked.

Subtasks

1. Write `JSONRPCChannel` over `ChildProcess`: requests, replies, notifications and requests coming back.
2. Record one real turn from `codex app-server`, `agy acp` and `opencode acp`. Clean the recordings as in stage 4.
3. Write `CodexAgent`: `thread/start`, `thread/resume`, `turn/start`, `turn/steer`, `turn/interrupt`, `model/list`, and its approval and question requests. Define only the messages used, and ignore the rest safely.
4. Write one `ProtocolAgent` for the Agent Client Protocol. Antigravity and OpenCode are two small descriptions of it, not two copies.
5. Offer a permission choice only where the agent enforces it.
6. Write `AgentFinder`: which agents are installed, their version, models and effort levels, and the install or sign-in command if missing. Looking must never start a session.

Files: `UnderstoryHost/Agents/{JSONRPCChannel,CodexAgent,CodexSession,CodexWire,CodexEvents,ProtocolAgent,ProtocolSession,ProtocolWire,ProtocolEvents,AgentCatalog,AgentFinder}.swift`

---

# Work

## Stage 6. Each thread has its own folder, its changes and Undo

**Test:** `UndoTurnTests.undoRestoresFilesWithoutTouchingTheProject`
In a temporary repository with uncommitted work, two threads each get a worktree. One turn edits, adds, deletes and renames files. The test reads the changes, undoes the turn and compares every byte.
**Fails at first because** there is no git code.
**Passes when** the thread's folder is exactly as before the turn, ignored files are untouched, and the project's own folder, index and branches never changed.

Subtasks

1. Write `GitCommand`: argument lists, never a shell string, with a time limit and the user's hooks left alone.
2. Write `Worktree`: create from the current branch under `~/.understory/worktrees`, name the branch from the thread, and remove it only when nothing is uncommitted.
3. Run `.understory/setup` once in a new worktree if the project has that file. Show its output. If it fails, stop the thread with the reason.
4. Write `TurnSnapshot`: save the working files before and after each turn under a private git ref, through a temporary index.
5. Write `UndoTurn`. Refuse, and say why, if a file changed after the turn ended.
6. Write `ChangeList` and `ChangedLines` from git's own diff. Fold files over 400 changed lines. Mark binary files as such.
7. A plain folder without git works. It has no worktree, changes or Undo, and says so.

Files: `UnderstoryHost/Workspace/{GitCommand,Worktree,ProjectSetup,TurnSnapshot,UndoTurn,ChangeReader,WorkspaceFile}.swift`, `UnderstoryKit/Threads/{ChangeList,ChangedLines}.swift`

## Stage 7. Six threads run together and only the waiting one asks

**Test:** `ThreadSupervisorTests.sixThreadsOneAsks`
Six threads run the practice agent at once: one waits for approval, one asks a question then is answered, one has two queued messages, one fails, one finishes, one is still working when the host is killed and restarted.
**Fails at first because** nothing connects agents to threads.
**Passes when** each ends in its expected status, queued messages run once and in order, exactly one notice is raised per request, and the interrupted thread says it was interrupted without sending anything twice.

Subtasks

1. Write `ThreadSupervisor`, an actor that owns running sessions and is the only writer of thread events.
2. Write `MessageQueue`: edit, remove, and Send now, which steers if the agent can and otherwise stops and sends.
3. Write `PendingRequest` for commands, file edits, plans and questions. One answer wins if two devices answer. Include what a subagent asks, with its name.
4. After a restart, resume sessions only when the person sends the next message.
5. Settle finished threads after the chosen time. New activity reopens one. A thread that waits never settles.
6. Write `PracticeAgent` and `PracticeScenes`: the named scenes in [VisualCheck](Documentation/VisualCheck.md), with a held clock. Only tests use them.
7. Name a thread from the first line of its first message. No model call.
8. When an agent reports a limit, stop the thread with its reset time.

Files: `UnderstoryKit/Supervision/{ThreadSupervisor,ThreadRunner,SupervisorProblem,ThreadWorkspace,UpdateFan,SettingsStore,ThreadTitle,PendingRequest,SettleRule,AttentionNotice}.swift`, `UnderstoryKit/Tests/UnderstoryTesting/{PracticeAgent,PracticeScript,PracticeText,PracticeScene,PracticeHost,PracticeWorkspace,HeldClock}.swift`

## Stage 8. The host runs by itself on Mac and Linux

**Test:** `UnderstoryCommandTests.commandRunsAThreadAgainstALiveHost`
Runs the built `understory` program: serve, start a thread, wait for its request, answer it, print the result, stop. The same test runs on the Mac and in a Linux container.
**Fails at first because** there is no program.
**Passes when** both platforms print the same result, a second host refuses to start and names the first, and stopping leaves no process.

Subtasks

1. Write the commands: `serve`, `threads`, `show`, `start`, `send`, `answer`, `allow`, `devices`, `install`, `uninstall`, `doctor`. Add `--json` to the reading ones, so outside agents can use them.
2. Hold a lock file so one home has one host.
3. `install` registers a background item: a launchd agent on Mac, a systemd user service on Linux. `uninstall` removes it and nothing else.
4. Keep the computer awake only while a turn runs, if the setting is on: a power assertion on Mac, `systemd-inhibit` on Linux.
5. `doctor` checks agents, git, permissions, port, Tailscale and disk. Each line is right, or says what to do. Its output has no secrets or thread text.
6. Build Linux for x86-64 and ARM64 in Swift's official container with the matching static SDK. Check NIO against it first. If it does not link, use the container's normal build with a static Swift library.
7. Make the container machine for this stage and remove it after. Keep the build under `Release/`.

Files: `Sources/understory/{UnderstoryCommand,CommandWords,HostClient,ServeCommand,ThreadCommands,ThreadPrinter,DeviceCommands,BackgroundCommands}.swift`, `UnderstoryHost/Workspace/GitWorkspace.swift`, `UnderstoryKit/Connection/QRCode.swift`, `UnderstoryHost/Serving/{HostLifetime,HostLock,BackgroundItem,AwakeWhileWorking,HostDoctor}.swift`

---

# App

## Stage 9. A thread can be run start to finish in the Mac app

**Test:** `ThreadJourneyTests.runAThreadByKeyboardAndByButton`
Opens the real views in an offscreen window against a practice host. It works through the Mac accessibility tree: start a thread, send, queue a second message, allow a command, answer a question, find text, settle. It does this once by keyboard and once by pressing buttons.
**Fails at first because** there are no views.
**Passes when** both routes reach the same thread state, every control has a name, and an unsent draft survives switching threads and closing the window.

Subtasks

1. Write `HostModel`, one observable object that views read. It holds connections and thread states. Views never touch the network.
2. Lay out sidebar and thread with `NavigationSplitView` and PoiseKit. Order: waiting, pinned, recent, then Settled folded at the bottom. Rows show title, project, computer, and a status word.
3. Make only the oldest waiting row breathe, with PoiseKit's attention rule. It holds still under Reduce Motion.
4. Write the reply view: headings, lists, tables, code and links from Foundation's Markdown, selectable, with lazily loaded rows. Open links in the browser.
5. Show work as one line that opens in place. Failures and requests are never folded.
6. Write the message box: text, pasted and dropped images, `@` for files, `/` for the agent's own commands, and one picker for agent, model, effort and permission.
7. Write the request card with the exact command, folder and agent's own choices. Return never approves by accident.
8. Add the menu bar and standard shortcuts, system find, and Open in New Window.

Files: `UnderstoryUI/Navigation/{HostModel,ComputerModel,AppLaunch,MainWindow,ThreadSidebar,ThreadGroups,ThreadRow,ThreadMenu,ThreadActions,NewThreadView,AddProjectView}.swift`, `UnderstoryUI/Threads/{ThreadView,ThreadHeader,ThreadItemView,ThreadFinder,ReplyBlock,ReplyText,CodeBlock,ReplyTable,ActivityLine,RequestCard,QuestionCard,HostImage,ThreadStatusMark}.swift`, `UnderstoryUI/Composer/{MessageBox,AttachmentStrip,MentionList,AgentPicker,QueuedMessages,DraftStore}.swift`, `App/{UnderstoryApp,AppMenus}.swift`

## Stage 10. Changes, settings, pairing and first run are finished

**Test:** `PoiseContractTests.everySurfaceMeetsPoise`
Lists every surface in the app, renders each at normal, narrow and largest text, and checks it against PoiseKit's own contracts. Then it runs `poise audit . --check`.
**Fails at first because** these surfaces are missing from the list the test requires.
**Passes when** every surface is present, every contract's `problems` is empty, nothing is clipped, and the audit exits 0.

Subtasks

1. Write the Changes panel: files, then lines, with plus and minus signs as well as tone. Add a whitespace switch, Quote, Open in Editor, and Undo Turn naming the files it affects.
2. Open any file from a reply or Changes in Quick Look, with images stepping from one to the next. A remote file is fetched first.
3. Write the one settings page: the nine controls in [Density](Documentation/Density.md), Reset to Defaults and How It Works. Name the computer it changes.
4. Write connecting: computers found on the network with one Connect button, the question on the Mac, the devices already connected, and Revoke, which cuts the device off at once.
5. Write first run with `PoiseFirstRun`: set up this Mac or connect a computer. Skippable from the first frame. A missing agent shows one command to copy.
6. Write the empty, offline, stopped and wrong-version states. Each names the thing and the next step.
7. Send one notice when a thread needs a person. Selecting it opens that thread. Ask for permission the first time a thread waits.
8. Add the open-source notices to the About window.

Files: `UnderstoryUI/Changes/{ChangesPanel,ChangedFileView,UndoTurnConfirmation,FilePreview,FileLink}.swift`, `UnderstoryUI/Devices/{AskingDeviceNotice,ComputerFinder,PairedDeviceList,ConnectComputerView,ComputerKeychain,SheetFrame}.swift`, `UnderstoryUI/Settings/{SettingsPage,SettingsContent,FirstRunContent,AboutView}.swift`, `UnderstoryUI/Navigation/{EmptyState,OfflineState,NeedsYouNotice,SidebarFooter,ActionMenu}.swift`, `UnderstoryKit/Connection/HostAddress.swift`, `UnderstoryKit/Tests/UnderstoryTesting/PracticePairing.swift`

## Stage 11. Signed builds run on Mac, iPhone, iPad and Linux

**Test:** `SignedBuildTests.everyBuildRuns`, in `Tools`.
Checks each signature. Runs a real agent's thread through the host inside each Mac app, asks the real host for its threads on bare Linux, and opens the app on the iPhone and iPad.
Changed 31 December 2026: Drew removed the practice mode these checks used to play. Only the automatic tests still use a scripted agent, kept in `UnderstoryKit/Tests/UnderstoryTesting`.
**Fails at first because** there are no signed builds.
**Passes when** every signature is right, the agent answers, Linux lists its threads, and the app stays open on both devices.

Subtasks

1. Fit the views to iPhone and iPad: one column when narrow, two when wide, 60-point touch targets, and the message box above the keyboard.
2. Reconnect when the phone app returns to the front. Say plainly that phone notices arrive only while it is connected.
3. Write `SignedBuild` in Swift: refuse unless the commit is pushed, clone it fresh, and call command line `xcodebuild` with the Apple Development identity and settings already used by `recluse-the-hut/scripts/signed.sh`.
4. Put the `understory` program and its background item inside the Mac app. Turn on the hardened runtime.
5. Make the App Store edition from the same target without the host. Prove it is sandboxed and holds no host program.
6. Take the icon from the brand maker: Understory's U in `#B8783C`. Point the existing `icons.json` entry at these files, then run `icons check`.
7. Sign the download edition with Developer ID and notarize it through `recluse-members/packaging`. Put the Mac and Linux files in `Release/`. Do not publish them.
8. Install on Drew's iPhone and iPad with `devicectl`. If a keychain prompt appears, cancel it, record what asked, and mark the stage Incomplete.

Files: `Tools/Sources/SignedBuild/{SignedBuild,Shell,PushedCommit,AppleBuild,LinuxBuild,DeviceInstall}.swift`, `UnderstoryUI/Devices/{BundledHost,ComputerStore}.swift`

---

# Look

## Stage 12. Every screen is looked at once and recorded

**Test:** `VisualRecordTests.everyShotIsAnswered`, in `Tools`.
It checks that the record is complete. It does not judge the answers.
**Fails at first because** there is no record.
**Passes when** all 40 rows in [VisualCheck](Documentation/VisualCheck.md) are filled, each image matches its recorded hash, each `FAIL` has a note, each `NOT RUN` has a reason, and no source file differs from the tag `visual-check-build`.

Subtasks

1. Tag the stage 11 commit `visual-check-build`. Make the Harbour project and its threads.
2. Take and answer the 18 Mac shots, M01 to M18.
3. Take and answer the 8 iPad shots, T01 to T08, then the 10 iPhone shots, P01 to P10.
4. Take and answer the 4 Linux shots, L01 to L04.
5. Write `Findings.md`: counts of pass, fail and not run, then each failure with its shot and note, most serious first.
6. Run the test, commit the record, remove the Harbour threads and restore device settings. **Stop.**

**This stage changes no code.** A failure is a finding, not a task. The plan ends with an honest record, even if some answers are `FAIL`. Fixes are separate work that Drew starts.

---

## After the plan

Not part of these stages: publishing a release, changing recluse.studio, App Store submission, and retiring the current app. The current Understory stays as it is, including its Linux window.
