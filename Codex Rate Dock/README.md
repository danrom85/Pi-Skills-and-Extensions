# Codex Rate Dock

A tiny native macOS menu-bar app that shows your remaining Codex rate-limit credits.

Example menu-bar text:

```text
5h 97% | W 84%
```

`5h` is the short window. `W` is the weekly window.

## Requirements

- macOS 14 or newer
- OpenAI Codex installed either standalone at `/Applications/Codex.app` or bundled with ChatGPT at `/Applications/ChatGPT.app`
- You must be signed in to Codex
- Xcode Command Line Tools for building from source

Install the command line tools with:

```sh
xcode-select --install
```

## Install from source

```sh
git clone https://github.com/danrom85/Pi-Skills-and-Extensions.git
cd "Pi-Skills-and-Extensions/Codex Rate Dock"
./scripts/build.sh --install
open "$HOME/Applications/Codex Rate Dock.app"
```

To start automatically at login:

```sh
./scripts/install-launch-agent.sh
```

To remove the login item:

```sh
./scripts/uninstall-launch-agent.sh
```

## Build without installing

```sh
./scripts/build.sh
open "build/Codex Rate Dock.app"
```

## Run tests

```sh
./scripts/test-parser.sh
```

## Create a zip for a GitHub Release

```sh
./scripts/package.sh
```

The zip is written to:

```text
build/Codex Rate Dock.zip
```

## How it works

Codex Rate Dock launches Codex's local `app-server` command and requests `account/rateLimits/read`. It does not ask for, store, or transmit your OpenAI token.

If the app cannot refresh usage, it keeps the last known value and marks it stale after 2 minutes.

## Privacy

- No network calls are made by this app directly.
- No OpenAI tokens are stored by this app.
- Debug logs, when requested from the menu, are written locally to `~/Library/Logs/`.

## Troubleshooting

If the menu says `Codex: unavailable` or `Codex: closed`:

1. Confirm Codex is installed, either at `/Applications/Codex.app` or through `/Applications/ChatGPT.app`.
2. Open Codex or ChatGPT and make sure Codex is signed in.
3. Choose **Refresh Now** from the menu.
4. Choose **Save Debug Log** and check `~/Library/Logs/codex-rate-dock-appserver.txt`.

## Notes

This is an unofficial utility. It depends on Codex's local app-server interface, which can change in future Codex releases.

## License

MIT
