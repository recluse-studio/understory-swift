# Working in this repository

Read [IMPLEMENTATION.md](IMPLEMENTATION.md) first. It owns the order of work and its status.

## Code standard

1. **Swift only.** No JavaScript, web views, shell scripts or Python. The few exceptions are listed in [Architecture](Documentation/Architecture.md#what-is-not-swift).
2. **Under 300 lines a file is the aim. 500 is the hard limit.** Split by job, never into numbered parts.
3. **Every file opens with a comment saying what it does**, in one or two plain sentences on the first line. In `Package.swift` it follows the tools version line.
4. **Names describe.** A file is named for its main type, and the type for what it is: `ThreadLog`, `UndoTurn`, `PairedDevice`. Never Utilities, Helpers, Manager, Common, Shared, Core, Misc, Types, Models, or a stage number.
5. **Terse.** Prefer value types, `guard`, and the standard library. One job per function. No dead code, no TODO, no wrapper that only forwards, no comment that repeats the code.
6. **Safe.** Swift 6 language mode with complete concurrency checking. No force unwraps and no `try!` outside tests. A failure is shown, never swallowed.
7. **Apple's formatter decides layout**: `swift format`, 120 columns.
8. **PoiseKit first.** Settings, sidebars, menus, dialogs and notices use its parts. Update it only with `poise sync`.

`RepositoryStandardTests`, made in stage 1, enforces rules 1 to 5 and 7 where a machine can.

## Hard rules

- Nothing runs on GitHub Actions. No workflow files and no pull requests: commit to `main` and push.
- No Xcode app and no simulators. Use `swift build`, `swift test`, and command line `xcodebuild` for signed builds.
- Only Drew enters keychain passwords. Never create a keychain or set its password.
- Agents run on the subscriptions already signed in. Never pass them a metered API key.
- Never read or write `~/.undrstry`, the current app's data. This app uses `~/.understory`.
- No Windows and no Intel Mac.
