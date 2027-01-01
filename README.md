# Understory

Run several coding agents and see which one needs you. A Swift app for Mac, iPhone and iPad, with a host for Linux. Free and open source.

## Get it

| | Needs | Download |
|---|---|---|
| Mac | Apple silicon, the latest macOS | [Understory-mac.dmg](https://github.com/recluse-studio/understory-swift/releases/latest/download/Understory-mac.dmg) |
| Linux, Intel or AMD | Typed commands. No window | [understory-linux-x86_64.tar.gz](https://github.com/recluse-studio/understory-swift/releases/latest/download/understory-linux-x86_64.tar.gz) |
| Linux, ARM | Typed commands. No window | [understory-linux-aarch64.tar.gz](https://github.com/recluse-studio/understory-swift/releases/latest/download/understory-linux-aarch64.tar.gz) |
| iPhone and iPad | The latest iOS | Coming to the App Store |

It works with the agents you already have: Claude Code, Codex, Antigravity and OpenCode. Install and sign in to at least one first. Understory has no account and no usage tracking.

## On a Mac

1. Open the download and drag Understory to Applications.
2. Open it and choose Add Project.
3. Pick an agent, write what to do, and send it.

Agents keep working when the window is closed. Threads that wait for an answer come first in the list.

To remove it, run this first, then put the app in the Trash. Your threads stay in `~/.understory`.

```sh
/Applications/Understory.app/Contents/Helpers/understory uninstall
```

## On Linux

```sh
tar xzf understory-linux-x86_64.tar.gz
./understory doctor
./understory install
./understory start "What to do" --project ~/my-project --wait
```

`./understory help` lists every command.

## iPhone and iPad

Choose Connect a Computer and pick yours. The computer asks whether to let the device in. A device signed in to the same Tailscale account connects at once.

## For developers

- [Code standard](AGENTS.md)
- [Folder architecture](Documentation/Architecture.md)
- [Implementation plan](IMPLEMENTATION.md)

MIT licensed. See [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md).
