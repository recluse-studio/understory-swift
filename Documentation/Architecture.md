# Folder architecture

## What Apple does

Apple publishes no single required layout. This one follows three Apple sources, read on 30 December 2026:

- [Organizing your code with local packages](https://developer.apple.com/documentation/xcode/organizing-your-code-with-local-packages): move code into Swift packages that live in the app's own repository.
- [Managing files and folders in your Xcode project](https://developer.apple.com/documentation/xcode/managing-files-and-folders-in-your-xcode-project): keep those packages together in a `Packages` group, with groups that match real folders.
- Apple's [Backyard Birds](https://github.com/apple/sample-backyard-birds) and [Food Truck](https://github.com/apple/sample-food-truck) samples: a thin app folder, a `Configuration` folder, one data package, one interface package, and folders **named for features** (Birds, Orders, Store), never Views, Models and Controllers.

**File length.** No Apple line limit was found. Measured in those samples: Backyard Birds has 114 Swift files, median 42 lines, longest 282. Food Truck has 82, median 94, longest 380. Each opens with an `Abstract:` comment. Our aim of 300 matches what Apple ships.

## Layout

```
understory-swift/
├── Understory.xcodeproj        One app target for Mac, iPhone and iPad; folders sync from disk
├── Configuration/              Build settings, entitlements, Info.plist, background-item plist
├── App/                        The app entry, menus and app icon. Nothing else
├── Packages/
│   ├── UnderstoryKit/          What a thread is and how it behaves. Every platform
│   │   ├── Sources/UnderstoryKit/{Threads,Connection,Supervision}/
│   │   ├── Tests/UnderstoryTesting/                A scripted agent for automatic tests only
│   │   └── Tests/UnderstoryKitTests/
│   ├── UnderstoryHost/         Runs agents and git, serves devices. Mac and Linux
│   │   ├── Sources/UnderstoryHost/{Agents,Workspace,Serving}/
│   │   ├── Sources/understory/                     The command
│   │   └── Tests/UnderstoryHostTests/
│   ├── UnderstoryUI/           Every screen. Mac, iPhone and iPad
│   │   ├── Sources/UnderstoryUI/{Navigation,Threads,Composer,Changes,Devices,Settings}/
│   │   └── Tests/UnderstoryUITests/
│   └── PoiseKit/               Recluse's design parts, kept by `poise sync`
├── Tools/                      A Swift package: standards test, signed builds, visual record
└── Documentation/
```

`Sources/<Target>` and `Tests/<Target>Tests` are Swift Package Manager's own convention.

## How it runs

```
Mac app ─┐
iPhone ──┼── messages over TLS ── host (`understory serve`) ── agent command lines
iPad ────┤                              ├── git
command ─┘                              └── ~/.understory
```

- **One host, one way in.** The Mac app is a client of the host just as the phone is. Quitting the app leaves agents working.
- **One history.** Each thread is an append-only file of events. Every screen is computed from it.
- **Dependencies point one way.** UI and Host depend on Kit. Kit depends on neither, and never names an agent.

## What is not Swift

| Item | Why |
|---|---|
| `.xcodeproj`, `.plist`, `.xcconfig`, `.entitlements`, asset catalog | Apple's own formats |
| BoringSSL, inside Apple's swift-nio-ssl and swift-crypto | TLS on Linux. Never write our own |
| The offline book inside PoiseKit | Ships with the kit |

Outside packages allowed: `swift-nio`, `swift-nio-ssl`, `swift-crypto`, `swift-certificates`. All are Apple's, and only UnderstoryHost uses them.

## How a device connects

There are no codes. Drew asked for one press (30 December 2026).

1. The host announces its name, address and port with Bonjour. On Linux, Avahi does it where it is installed; otherwise a person types the address once.
2. The device lists what it finds. A person presses Connect.
3. A device signed in to the same Tailscale account is let in at once. The host asks Tailscale who owns the address, and only believes it when both ends are Tailscale addresses. Any other device waits until a person presses Allow on the computer, or runs `understory allow`.
4. The device gets its own token and remembers the host's certificate. Later lines must show the same one.

**What this does not protect against:** the first connection trusts whichever computer answers. Someone already on the same network could pose as the Mac at that moment. Connecting through Tailscale avoids this.

## Mac App Store: a known conflict

Apple requires Mac App Store apps to be [sandboxed, self-contained and working without another app](https://developer.apple.com/app-store/review/guidelines/) (2.4.5 and 4.2.3). A sandboxed app cannot run the user's own `claude` or `codex` with their files and sign-ins. So the sources produce two Mac editions:

- **Download edition:** the app and the host. This is the full product.
- **App Store edition:** the app without the host, like the phone. It connects to a host.

Practice threads are only for tests, and nobody using the app sees them (Drew, 31 December 2026). So App Review needs a computer to connect to. Apple has not reviewed the app, so approval is unproven.
