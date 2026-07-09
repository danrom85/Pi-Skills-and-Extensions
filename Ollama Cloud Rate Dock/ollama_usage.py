#!/usr/bin/env python3
"""Ollama Usage Menu Bar App - Python/rumps version"""

import rumps
import requests
import re
import subprocess
import shutil
import tempfile
import os
import uuid
from pathlib import Path
from datetime import datetime


class OllamaUsageApp(rumps.App):
    def __init__(self):
        super(OllamaUsageApp, self).__init__(
            "☁️—",
            quit_button=None,
        )
        self.session_cookie = self._load_cookie()
        self.usage = None
        self.error = None
        self.poll_interval = 120  # seconds
        self._poll_timer = rumps.Timer(self._poll_tick, self.poll_interval)
        self._poll_timer.start()

        if self.session_cookie:
            self._fetch()
        else:
            self._update_menu()

    # ── Cookie persistence ──

    @staticmethod
    def _load_cookie():
        defaults = os.path.expanduser("~/.ollama-usage.json")
        try:
            import json
            with open(defaults) as f:
                return json.load(f).get("session_cookie", "")
        except (FileNotFoundError, json.JSONDecodeError):
            return ""

    @staticmethod
    def _save_cookie(cookie):
        defaults = os.path.expanduser("~/.ollama-usage.json")
        import json
        with open(defaults, "w") as f:
            json.dump({"session_cookie": cookie}, f)

    # ── Firefox cookie extraction ──

    @staticmethod
    def _extract_firefox_cookie():
        profiles_dir = Path.home() / "Library" / "Application Support" / "Firefox" / "Profiles"
        if not profiles_dir.exists():
            raise RuntimeError("No Firefox profiles directory found")

        profiles = list(profiles_dir.iterdir())
        # Prefer .default-release
        profile = next((p for p in profiles if p.name.endswith(".default-release")), None)
        if not profile:
            profile = next((p for p in profiles if p.name.endswith(".default")), None)
        if not profile:
            raise RuntimeError("No Firefox default profile found")

        cookies_db = profile / "cookies.sqlite"
        if not cookies_db.exists():
            raise RuntimeError("No cookies.sqlite found in Firefox profile")

        # Copy to temp to avoid WAL lock
        tmp = Path(tempfile.gettempdir()) / f"ollama-usage-cookies-{uuid.uuid4().hex}.sqlite"
        shutil.copy2(cookies_db, tmp)
        # Copy WAL/SHM if present
        for ext in ("-wal", "-shm"):
            src = Path(str(cookies_db) + ext)
            if src.exists():
                shutil.copy2(src, Path(str(tmp) + ext))

        try:
            result = subprocess.run(
                ["/usr/bin/sqlite3", str(tmp),
                 """
                 SELECT value
                 FROM moz_cookies
                 WHERE host IN ('ollama.com', '.ollama.com')
                   AND name = '__Secure-session'
                 ORDER BY lastAccessed DESC
                 LIMIT 1;
                 """],
                capture_output=True, text=True, timeout=5
            )
            cookie = result.stdout.strip()
            if not cookie:
                raise RuntimeError("No __Secure-session cookie found for ollama.com. Make sure you're signed in to ollama.com in Firefox.")
            return cookie
        finally:
            # Cleanup temp
            for ext in ("", "-wal", "-shm"):
                p = Path(str(tmp) + ext if ext else str(tmp))
                try:
                    p.unlink(missing_ok=True)
                except Exception:
                    pass

    # ── Fetch & parse ──

    def _fetch(self):
        if not self.session_cookie:
            self.error = "No session cookie set. Open Settings to set it."
            self.usage = None
            self._update_menu()
            return

        try:
            resp = requests.get(
                "https://ollama.com/settings",
                headers={
                    "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36",
                    "Cookie": f"__Secure-session={self.session_cookie}",
                },
                timeout=15,
            )
            if resp.status_code != 200:
                self.error = f"HTTP error: {resp.status_code}"
                self.usage = None
                self._update_menu()
                return

            html = resp.text
            self.usage = self._parse_usage(html)
            self.error = None
        except Exception as e:
            self.error = str(e)
            self.usage = None

        self._update_menu()

    @staticmethod
    def _parse_usage(html):
        def extract_percent(near_label):
            idx = html.find(near_label)
            if idx == -1:
                raise ValueError(f"Could not find '{near_label}' in HTML")
            snippet = html[idx:idx+300]
            m = re.search(r"(\d+(?:\.\d+)?)%\s+used", snippet)
            if not m:
                raise ValueError(f"Could not find percentage near '{near_label}'")
            return float(m.group(1))

        def extract_reset(near_label):
            idx = html.find(near_label)
            if idx == -1:
                return "unknown"

            # The reset message follows the full usage meter. It can be several
            # thousand characters after its label when multiple model segments
            # are present, so do not limit the search to a short HTML snippet.
            m = re.search(r"Resets\s+in\s+([^<]+)", html[idx:])
            return m.group(1).strip() if m else "unknown"

        session_pct = extract_percent("Session usage")
        session_reset = extract_reset("Session usage")
        weekly_pct = extract_percent("Weekly usage")
        weekly_reset = extract_reset("Weekly usage")
        plan = "Pro" if ("Pro plan" in html or "Usage (Pro)" in html) else "Free"

        return {
            "plan": plan,
            "session_percent": session_pct,
            "session_left_percent": 100 - session_pct,
            "session_resets_in": session_reset,
            "weekly_percent": weekly_pct,
            "weekly_left_percent": 100 - weekly_pct,
            "weekly_resets_in": weekly_reset,
            "fetched_at": datetime.now(),
        }

    # ── Menu updates ──

    def _update_menu(self):
        self.menu.clear()

        if self.usage:
            session_left = self.usage["session_left_percent"]
            weekly_left = self.usage["weekly_left_percent"]
            session_icon = self._remaining_icon(session_left)
            weekly_icon = self._remaining_icon(weekly_left)
            self.title = f"☁️ S{session_left:.0f}% W{weekly_left:.0f}%"

            self.menu.add(rumps.MenuItem(f"Ollama Cloud — {self.usage['plan']}", callback=None))
            self.menu.add(None)  # separator
            self.menu.add(rumps.MenuItem(f"{session_icon} Session:  {session_left:.1f}% left", callback=None))
            self.menu.add(rumps.MenuItem(f"  Resets in {self.usage['session_resets_in']}", callback=None))
            self.menu.add(rumps.MenuItem(f"{weekly_icon} Weekly:   {weekly_left:.1f}% left", callback=None))
            self.menu.add(rumps.MenuItem(f"  Resets in {self.usage['weekly_resets_in']}", callback=None))
            self.menu.add(None)
            ago = self._time_ago(self.usage["fetched_at"])
            self.menu.add(rumps.MenuItem(f"Updated {ago}", callback=None))
        elif self.error:
            self.title = "☁️⚠️"
            self.menu.add(rumps.MenuItem(f"Error: {self.error}", callback=None))
        else:
            self.title = "☁️—"
            self.menu.add(rumps.MenuItem("No data. Set cookie in Settings.", callback=None))

        self.menu.add(None)
        self.menu.add(rumps.MenuItem("Refresh", callback=self._on_refresh))
        self.menu.add(rumps.MenuItem("Detect Firefox Cookie", callback=self._on_detect))
        self.menu.add(rumps.MenuItem("Settings…", callback=self._on_settings))
        self.menu.add(None)
        self.menu.add(rumps.MenuItem("Open ollama.com/settings", callback=self._on_open_settings_page))
        self.menu.add(rumps.MenuItem("Quit", callback=self._on_quit))

    @staticmethod
    def _remaining_icon(percent_left):
        if percent_left > 50:
            return "🟢"
        if percent_left > 20:
            return "🟠"
        return "🔴"

    @staticmethod
    def _time_ago(dt):
        diff = (datetime.now() - dt).total_seconds()
        if diff < 60:
            return "just now"
        if diff < 3600:
            return f"{int(diff/60)}m ago"
        if diff < 86400:
            return f"{int(diff/3600)}h ago"
        return f"{int(diff/86400)}d ago"

    # ── Polling ──

    def _poll_tick(self, _):
        if self.session_cookie:
            self._fetch()

    # ── Actions ──

    def _on_refresh(self, _):
        self._fetch()

    def _on_detect(self, _):
        try:
            cookie = self._extract_firefox_cookie()
            self.session_cookie = cookie
            self._save_cookie(cookie)
            self._fetch()
            rumps.notification("Ollama Usage", "Cookie detected!", "Fetching usage…")
        except Exception as e:
            rumps.alert("Cookie Detection Failed", str(e))

    def _on_settings(self, _):
        response = rumps.Window(
            message="Paste your __Secure-session cookie from ollama.com",
            title="Ollama Cloud Settings",
            default_text=self.session_cookie,
            ok="Save",
            cancel="Cancel",
        ).run()
        if response.clicked:
            cookie = response.text.strip()
            if cookie:
                self.session_cookie = cookie
                self._save_cookie(cookie)
                self._fetch()

    def _on_open_settings_page(self, _):
        import webbrowser
        webbrowser.open("https://ollama.com/settings")

    def _on_quit(self, _):
        rumps.quit_application()


if __name__ == "__main__":
    OllamaUsageApp().run()
