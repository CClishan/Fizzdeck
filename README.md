# FizzDeck

**A local-first macOS workbench for vibe coders.**

FizzDeck puts local projects, AI conversations, and run checks in one native window. Pick up where you left off, review or undo AI changes, and see what might prevent a project from running.

Live site: [koroo.top/fizzdeck](https://koroo.top/fizzdeck)

Download the DMG for Apple Silicon and macOS 26+ from the [latest public release](https://github.com/CClishan/Fizzdeck/releases/latest).

No account, no telemetry, and no FizzDeck-hosted backend. Project metadata, session indexes, and settings stay on your Mac.

[中文说明](README.zh-CN.md)

**[v0.9.17 (Build 57)](https://github.com/CClishan/Fizzdeck/releases/tag/v0.9.17).** First-run discovery adds frosted depth folders and the 3D Cube mascot; Workbench adds live topology and snapshot memoization; Library adds unified-height frosted folder cards with Spacebar Quick Look and Cards/Table morphing; hover peeks morph into visual handoff cards with Markdown/PNG export; and stacks group by capability alongside Doctor port ownership and one-click Agent handoff. [MCP setup](docs/AGENT_CONTEXT_MCP.md) · [Release notes](docs/releases/v0.9.17.md).

System Shortcuts require a build signed with an Apple Team ID. The default ad-hoc DMG has none. You can still open projects, copy handoff cards, and check project health in FizzDeck. See [verification details](docs/SYSTEM_INTEGRATION.md).

## Three problems, solved first

### Remember

- **Plain-language mode is on by default.** Commit, Stash, and Pull appear as "save a version," "put changes aside," and "bring down the new cloud changes." Switch back to Git terminology at any time.
- **Cross-project conversation timeline.** Browse Codex, Claude, and other AI sessions by day. Each entry shows the first request, touched files, final status, and cost.
- **Local search in Chinese.** SQLite FTS5 indexes conversations across projects. Searches of one or two characters use a short-query fallback. Open a conversation from the search box or the `⌘K` results.
- **Clipboard-only handoff card.** Copy project state and recent conversations as Markdown for any agent. FizzDeck redacts secrets before copying and does not write to the project.
- **Cross-agent recap.** Choose 7d, 30d, 90d, or all indexed history. Compare session counts, recorded agent time, estimated cost, and tokens. See project trends, active days and streaks, and any turn counts and test results recorded in the logs. Copy Markdown or a light or dark PNG. FizzDeck hides project names in PNGs by default. Optional recap polish sends only aggregate figures and requires approval for each request.

### Rewind

- **Pre-conversation mark.** FizzDeck records the worktree in temporary Git objects before the conversation. It does not move branches or add to branch history, so the mark does not appear in `git log`.
- **Review and restore changes.** Compare the worktree before and after the conversation. Restore selected files or return the whole worktree to the conversation start. FizzDeck lists files created after the conversation and keeps them by default.
- **Save a version.** Commit the current changes in the Version tab. FizzDeck can generate the commit message from rules or optionally polish it with AI.
- **Block secrets before push.** FizzDeck checks whether `.env` is ignored and whether tracked files contain common secret patterns. If a check finds a risk, FizzDeck blocks the push and explains why.

### Run

- **Doctor in the sidebar.** Doctor checks focused projects for run state, dependencies, ports, secrets, and version protection. It suggests a next step when one is available.
- **Idle-project cleanup.** Find dependencies, caches, and build output you can remove. FizzDeck moves them to the system Trash by default. You can restore or regenerate them as needed.
- **Local environment and Git identity.** Check Node, Git, and agent CLI status inline, and fix a missing Git name or email without opening a terminal.
- **Preflight on the Run tab.** See blockers first. Missing dependencies, port conflicts, and missing `.env` files can be handled in place.
- **Error help from logs.** Get a plain-language explanation or copy a prompt you can paste into an agent.

### Optional AI summaries (off by default)

- Choose **Agent CLI (no key)**, **OpenAI-compatible API (key in macOS Keychain)**, or a **local model (Ollama / LM Studio)**.
- FizzDeck sends only the project name, file names, change counts, and a redacted one-line description of the task. It does not send full conversations or source code.
- FizzDeck runs Agent CLI summaries in an isolated working directory to keep its own sessions out of project lists.
- Timeouts, missing logins, and offline failures fall back silently to rule-based summaries.

## Four project tabs

| Tab | What it is for |
|---|---|
| **Progress** | “Where did I leave off?”, the daily conversation timeline, conversation marks, touched files, and restore actions; switch to all raw sessions when needed. |
| **Run** | Doctor issues, start/stop controls, scripts, tests, and live logs; errors can be explained or copied as an agent prompt. |
| **Version** | Branch, changes, diffs, and history. Open the right pane for staging, saving a version, or syncing. |
| **Project info** | Intro, note, stack, disk usage, cleanup entry, and a compact list of README / AGENTS / HANDOFF docs with preview. |

## Install

### Default build: ad-hoc signature

The repository's default package uses an ad-hoc signature and has no Apple notarization. Verify the download before installing:

1. Download the DMG and its `.sha256` file from the same GitHub release. In the download directory, run `shasum -a 256 -c FizzDeck-0.9.17-arm64.dmg.sha256` and check for `OK`.
2. Open the DMG, drag FizzDeck to Applications, then try opening the app.
3. If macOS blocks it and you trust the download, open **System Settings → Privacy & Security** and choose **Open Anyway** for FizzDeck.

### Build a Developer ID + notarized package

Signing identity and notarization credentials are injected with environment variables or arguments. The repository contains no certificates, Apple IDs, or app-specific passwords.

```sh
export DEVELOPER_ID_APP="Developer ID Application: <your name> (<TEAMID>)"
export NOTARY_PROFILE="<notarytool keychain profile>"
./macos/script/package_dmg.sh --notarize
```

Or pass the identity explicitly:

```sh
./macos/script/package_dmg.sh \
  --sign-identity "$DEVELOPER_ID_APP" \
  --notarize
```

`--notarize` submits the DMG with `xcrun notarytool submit --keychain-profile "$NOTARY_PROFILE" --wait`, then runs `stapler staple`, `stapler validate`, and `spctl` verification. See [macos/README.md](macos/README.md) for all options and credential setup.

## Quick start

The build and DMG examples use the current source checkout.

### Build the native app

Accept the Xcode license once if needed:

```sh
sudo xcodebuild -license accept
```

Build, launch, and verify the process:

```sh
./macos/script/build_and_run.sh --verify
```

The default source build is `0.9.17`, Build `57`. Override it when needed:

```sh
VERSION=0.9.17 BUILD_NUM=57 ./macos/script/build_and_run.sh --build-only
```

The app bundle is written to `macos/dist/FizzDeck.app`. To work in Xcode, open `macos/Package.swift`.

Run tests:

```sh
swift test --package-path macos
```

### Package a DMG

```sh
./macos/script/package_dmg.sh
```

The default output is `macos/dist/FizzDeck-0.9.17-arm64.dmg`, plus a matching `FizzDeck-0.9.17-arm64.dmg.sha256`. The checksum is standard `shasum -a 256` output for in-app updates and GitHub Releases.

### Local web UI

The web UI shares `~/.repodeck` with the native app:

```sh
npm install
node start.mjs
```

This opens `http://127.0.0.1:4770`. Rebuild after changing `src/`:

```sh
npm run build
```

Stop the server:

```sh
./stop.sh
```

## Local data and privacy

FizzDeck does not upload project data or call a FizzDeck-hosted service. Development commands it starts may make their own network requests.

FizzDeck keeps shared state in `~/.repodeck` for compatibility with existing installations:

```text
~/.repodeck/
├── roots.json          # managed folders and display aliases
├── state.json          # stars, tags, groups, notes, and UI state
├── scan-cache.json     # scan cache
├── marks.json          # pre-conversation marks
├── session-search.sqlite # cross-project conversation FTS5 index
├── summaries/          # optional AI summary cache
└── logs/               # dev server logs
```

Development builds check the configured upstream for each focused project at most once every 24 hours. This contacts its Git host without pushing or changing the worktree. Project scripts still run only on request.

The native app is not sandboxed because it needs access to user-selected folders and must run project scripts. Only add trusted folders and review commands before running them.

## Project layout

```text
macos/                  SwiftUI app, resources, scripts, and tests
server.mjs              Web UI scanning, Git, process control, and HTTP API
src/                    Web UI source
src/landing/            Public landing page source
public/                 Built browser assets served by server.mjs
start.mjs               Web UI launcher
stop.sh                 Web UI stopper
```

## Current boundaries

- The native app targets Apple Silicon and macOS 26+. Public DMGs use an ad-hoc signature unless a release explicitly provides a Developer ID notarized build.
- Conversation marks depend on Git objects and usually survive about 14 days. Pinned marks last longer; non-Git projects only get plain marks.
- Restore overwrites or deletes the tracked changes you select. Files created after a conversation are kept by default and require a separate confirmation to delete.
- Optional AI summaries are off by default. A failed provider only affects the polished summary; rules still work.
- The web UI is a lightweight companion and does not replace native menu bar, notifications, terminal preferences, or notarized distribution.

## Status

FizzDeck is a source-first personal tool. The native app is the primary client, with a local web UI and a bilingual website.

License: see [LICENSE](LICENSE). Local use and builds are free; third-party assets keep their own terms.

Bundled assets: [Kubai Icons (MIT)](macos/Resources/Icons/LICENSE) · [LobeHub Icons (MIT)](macos/Resources/Icons/Models/LICENSE-LobeHub.txt) · [Simple Icons and individual notices](macos/Resources/Icons/Tools/NOTICE.md). The native interface uses the macOS PingFang system font.
