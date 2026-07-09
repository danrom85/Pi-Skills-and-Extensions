# Ollama Cloud Rate Dock

A small macOS menu-bar app that shows remaining Ollama Cloud usage for your own account.

Example menu-bar text:

```text
☁️ S82% W64%
```

`S` is session usage remaining. `W` is weekly usage remaining.

## Requirements

- macOS
- Python 3
- An Ollama account signed in at [ollama.com](https://ollama.com)

## Install

```sh
git clone https://github.com/danrom85/Pi-Skills-and-Extensions.git
cd "Pi-Skills-and-Extensions/Ollama Cloud Rate Dock"
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
python3 ollama_usage.py
```

## First-time setup

### Firefox auto-detect

1. Sign in to [ollama.com](https://ollama.com) in Firefox.
2. Start the app.
3. Click the ☁️ menu-bar icon.
4. Choose **Detect Firefox Cookie**.

### Manual cookie entry

If you do not use Firefox:

1. Sign in to [ollama.com](https://ollama.com) in your browser.
2. Open browser developer tools.
3. Find cookies for `ollama.com`.
4. Copy the value of `__Secure-session`.
5. Click ☁️ → **Settings…** and paste it in.

## What it shows

- Session usage remaining
- Weekly usage remaining
- Reset timers
- Plan type
- Auto-refreshes every 2 minutes

## Privacy and security

- This app uses your own Ollama web session cookie to fetch `https://ollama.com/settings`.
- Your cookie is stored locally at `~/.ollama-usage.json`.
- Your cookie is not included in this repository.
- Do not share your `~/.ollama-usage.json` file or your `__Secure-session` cookie.

## Notes

This is an unofficial utility. It depends on Ollama's settings page HTML, which can change.
