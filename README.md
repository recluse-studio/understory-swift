# Understory for Swift

A calm place to supervise coding agents, rewritten in Swift for Mac, iPhone, iPad and Linux. Only the thread waiting on you moves.

**Status:** planned, not built. The working app is still [Understory](https://github.com/recluse-studio/understory).

- [Implementation plan](IMPLEMENTATION.md): 12 stages, one test each
- [Code standard](AGENTS.md)
- [Folder architecture](Documentation/Architecture.md)
- [What was trimmed, and why](Documentation/Density.md)
- [The final visual check](Documentation/VisualCheck.md)

## Platforms

| Platform | What it gets |
|---|---|
| Mac, Apple silicon, macOS 27 | The app and the host that runs the agents |
| iPhone and iPad, iOS 27 | The app, connected to a Mac or Linux host with one button |
| Linux | The host and the `understory` command, always free. No window |

MIT licensed. See [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md).
