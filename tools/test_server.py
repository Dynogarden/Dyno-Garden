"""Funky Dino World test server: the web version, always up to date.

Serves the newest web build of the 3D game (godot/) to every computer and
phone on the local network, and rebuilds it by itself whenever something in
the Godot project changes. Open the address it prints on any device.

    python tools/test_server.py

What it does:
- Watches godot/ for changes. Once nothing has changed for QUIET_S seconds,
  it exports a debug web build into web_build/builds/<number>/. Only a build
  that finished cleanly goes live; a failed one is thrown away, the last good
  build stays up, and every open game shows a red note with the reason.
- Serves the live build with "always check" caching: browsers ask every time
  whether a file changed, so they never run an old build, but files that
  didn't change (like Godot's 31 MB engine) aren't downloaded again.
- Adds a small script to the game's page: a build number in the bottom-left
  corner, and when a newer build goes live the game saves itself and the page
  reloads into it.
- Copies godot/web_shell/ (the installable app's manifest, service worker,
  offline page and icons) next to every build.
- /status shows the live build, whether one is being made, and the last
  error and log lines (handy from a phone).
- Also serves everything over https on HTTPS_PORT, with certificates it makes
  and renews by itself (tools/local_https.py), so phones can install the game
  as an app. Each device installs the test server's certificate once: open
  /https on it for the steps.

Stop it with Ctrl+C. Builds and the log live in web_build/ (not in git).
"""
import hashlib
import html
import http.server
import json
import mimetypes
import os
import pathlib
import shutil
import socket
import ssl
import subprocess
import sys
import threading
import time
import urllib.parse

import local_https   # (tools/local_https.py: the https certificates)

ROOT = pathlib.Path(__file__).resolve().parent.parent
PROJECT = ROOT / "godot"
OUT = ROOT / "web_build"
BUILDS = OUT / "builds"
STATE_FILE = OUT / "state.json"
LOG_FILE = OUT / "server.log"

PORT = 8060              # the address is http://<this computer>:8060
HTTPS_PORT = 8443        # the secure address, https://<this computer>:8443 (installable as an app)
CONNECTION_TIMEOUT_S = 60   # an https connection that goes quiet this long is closed
QUIET_S = 3.0            # wait for this many quiet seconds after a change before building
POLL_S = 1.0             # how often the project is checked for changes
KEEP_BUILDS = 3          # old builds kept on disk (a page mid-load may still want one)
BUILD_TIMEOUT_S = 900    # give up on an export that takes longer than this
CHECK_EVERY_MS = 2000    # how often open games ask for a newer build
SAVE_WAIT_MS = 1200      # after asking the game to save, wait this long before reloading

# Not watched: Godot's own cache, files Godot rewrites while exporting
# (so a build doesn't set off another), and things that aren't in the game.
SKIP_DIRS = {".godot", "tools"}
# The installable app's files (manifest, service worker, icons): not part of
# Godot's project (it has a .gdignore), but copied next to every build, so watched.
WEB_SHELL = PROJECT / "web_shell"
SQUEEZE = ROOT / "tools" / "squeeze"   # packs each build into a smaller download
SQUEEZED = OUT / "squeezed"            # what it already packed, so the next build is quick
SQUEEZED_MAX = 600_000_000             # bytes: started over when it's more than this
SKIP_SUFFIXES = {".import", ".uid", ".md", ".tmp"}
SKIP_FILES = {"export_presets.cfg"}
# Lines in Godot's output that mean the build is broken even if it finished.
FAIL_MARKERS = ("SCRIPT ERROR", "Parse Error", "Failed to load script", "Failed to export")

# On Windows, run Godot without opening a console window (the server may run hidden at login).
NO_WINDOW = {"creationflags": subprocess.CREATE_NO_WINDOW} if sys.platform == "win32" else {}

mimetypes.add_type("application/wasm", ".wasm")
mimetypes.add_type("application/manifest+json", ".webmanifest")
mimetypes.add_type("text/javascript", ".js")
mimetypes.add_type("application/octet-stream", ".pck")

lock = threading.Lock()
state = {
    "build": 0,          # the live build's number (0: none yet)
    "built_at": 0.0,
    "next": 1,           # the number the next build gets
    "sources": "",       # fingerprint of godot/ the live build was made from
    "building": False,
    "error": "",         # why the last build failed ("" once a build succeeds)
    "error_at": 0.0,
    "etags": {},         # file name -> content hash, for the live build
}
https = {"on": False, "why": ""}   # whether the https server is running, and why not


def log(msg: str) -> None:
    line = time.strftime("%H:%M:%S ") + msg
    print(line, flush=True)
    with open(LOG_FILE, "a", encoding="utf-8") as f:
        f.write(time.strftime("%Y-%m-%d ") + line + "\n")


def save_state() -> None:
    keep = {k: v for k, v in state.items() if k != "building"}
    STATE_FILE.write_text(json.dumps(keep, indent=1), encoding="utf-8")


def load_state() -> None:
    if STATE_FILE.exists():
        try:
            state.update(json.loads(STATE_FILE.read_text(encoding="utf-8")))
        except (OSError, ValueError):
            pass
    state["building"] = False
    if state["build"] and not (BUILDS / str(state["build"]) / "index.html").exists():
        state["build"] = 0      # the live build's folder went missing


# ---- Watching the project ----

def fingerprint() -> str:
    """Changes whenever any watched file in godot/ is added, removed or saved."""
    h = hashlib.md5()
    for dirpath, dirnames, filenames in os.walk(PROJECT):
        here = pathlib.Path(dirpath)
        # Folders with a .gdignore aren't part of the game (backups, Blender files).
        dirnames[:] = sorted(d for d in dirnames
                             if d not in SKIP_DIRS and (here / d == WEB_SHELL or not (here / d / ".gdignore").exists()))
        for name in sorted(filenames):
            p = here / name
            if p.suffix in SKIP_SUFFIXES or name in SKIP_FILES:
                continue
            try:
                st = p.stat()
            except OSError:
                continue
            h.update(f"{p.relative_to(PROJECT)}|{st.st_mtime_ns}|{st.st_size}\n".encode())
    return h.hexdigest()


def watch() -> None:
    seen = fingerprint()
    changed_at = 0.0 if seen == state["sources"] and state["build"] else time.time() - QUIET_S
    if changed_at:
        log("The live build is older than the project: building.")
    while True:
        time.sleep(POLL_S)
        now = fingerprint()
        if now != seen:
            seen = now
            changed_at = time.time()
        if changed_at and time.time() - changed_at >= QUIET_S:
            changed_at = 0.0
            build(seen)
            # Anything saved while it was building gets the next build.
            if fingerprint() != seen:
                seen = fingerprint()
                changed_at = time.time()


# ---- Building ----

def file_hash(p: pathlib.Path) -> str:
    h = hashlib.md5()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def check_scripts(godot: str) -> tuple:
    """Godot exports scripts with mistakes in them without complaint, so every
    script is loaded once first (tools/check_scripts.tscn; --check keeps the
    game from touching any save). Returns (problem or "", Godot's output)."""
    try:
        run = subprocess.run(
            [godot, "--headless", "--path", str(PROJECT), "res://tools/check_scripts.tscn", "--", "--check"],
            capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300, **NO_WINDOW)
    except subprocess.TimeoutExpired:
        return "The script check took longer than 5 minutes.", ""
    output = run.stdout + run.stderr
    if run.returncode == 0 and "SCRIPTS OK" in output:
        return "", output
    # The first mistakes, with where they are (the "at:" line under each).
    # One mistake makes every script that uses that script fail too. Those
    # say "Could not resolve class" / "depended scripts", so errors from files
    # that never say that (where the real mistake is) are shown first.
    lines = output.splitlines()
    found = []      # (message, file)
    for i, line in enumerate(lines):
        if "SCRIPT ERROR" in line or "Parse Error" in line:
            where = lines[i + 1].strip() if i + 1 < len(lines) and "at:" in lines[i + 1] else ""
            where = where.replace("at: ", "").replace("GDScript::reload ", "").strip("()")
            text = line.strip().replace("SCRIPT ERROR: ", "") + (f" ({where})" if where else "")
            if text not in (t for t, _ in found):
                found.append((text, where.rsplit(":", 1)[0]))
    knock_on = {f for t, f in found if "Could not resolve" in t or "depended scripts" in t}
    first = [t for t, f in found if f not in knock_on] or [t for t, _ in found]
    return "A script has a mistake: " + (" | ".join(first[:2]) or "see the build log"), output


def build(sources: str) -> None:
    godot = shutil.which("godot")
    with lock:
        n = state["next"]
        state["next"] = n + 1
        state["building"] = True
        save_state()
    out = BUILDS / str(n)
    shutil.rmtree(out, ignore_errors=True)
    out.mkdir(parents=True)
    log(f"Building {n}...")
    started = time.time()
    problem = ""
    output = ""
    if not godot:
        problem = "Godot isn't on the PATH (the 'godot' command)."
    else:
        problem, output = check_scripts(godot)
    if godot and not problem:
        try:
            run = subprocess.run(
                [godot, "--headless", "--path", str(PROJECT), "--export-debug", "Web", str(out / "index.html")],
                capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=BUILD_TIMEOUT_S,
                **NO_WINDOW)
            output = run.stdout + run.stderr
            bad = [l.strip() for l in output.splitlines() if any(m in l for m in FAIL_MARKERS)]
            if run.returncode != 0:
                problem = f"Godot stopped with code {run.returncode}."
            elif not (out / "index.pck").exists():
                problem = "The export made no game data (index.pck)."
            if bad:
                problem = (problem + " " if problem else "") + " | ".join(bad[:4])
        except subprocess.TimeoutExpired:
            problem = f"The export took longer than {BUILD_TIMEOUT_S // 60} minutes."
    (OUT / f"build_{n}.log").write_text(output, encoding="utf-8")
    took = time.time() - started
    if problem:
        shutil.rmtree(out, ignore_errors=True)
        with lock:
            state.update(building=False, error=f"Build {n} failed: {problem}", error_at=time.time())
            save_state()
        log(f"Build {n} FAILED after {took:.0f} s: {problem} (full output: web_build/build_{n}.log)")
        return
    squeeze(godot, out)
    if WEB_SHELL.is_dir():   # the installable app's files go next to the game
        shutil.copytree(WEB_SHELL, out, dirs_exist_ok=True, ignore=shutil.ignore_patterns(".gdignore"))
    etags = {p.relative_to(out).as_posix(): file_hash(p) for p in out.rglob("*") if p.is_file()}
    with lock:
        state.update(build=n, built_at=time.time(), sources=sources, building=False,
                     error="", error_at=0.0, etags=etags)
        save_state()
    log(f"Build {n} is live ({took:.0f} s).")
    tidy_builds(n)


def squeeze(godot: str, out: pathlib.Path) -> None:
    """Makes the build a smaller download (tools/squeeze), like the published game. If that
    doesn't work, the build goes live as Godot made it."""
    if SQUEEZED.is_dir() and sum(p.stat().st_size for p in SQUEEZED.iterdir()) > SQUEEZED_MAX:
        shutil.rmtree(SQUEEZED, ignore_errors=True)   # (full of old models; it fills again by itself)
    try:
        run = subprocess.run(
            [godot, "--headless", "--path", str(SQUEEZE), "--script", "squeeze.gd", "--", str(out), str(SQUEEZED)],
            capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=BUILD_TIMEOUT_S, **NO_WINDOW)
        said = [l for l in (run.stdout + run.stderr).splitlines() if "SQUEEZED" in l]
        log(said[0] if said else "NOT SQUEEZED: tools/squeeze said nothing")
    except (subprocess.TimeoutExpired, OSError) as e:
        log(f"NOT SQUEEZED: {e}")


def tidy_builds(live: int) -> None:
    old = sorted((int(p.name) for p in BUILDS.iterdir() if p.is_dir() and p.name.isdigit() and int(p.name) != live))
    for k in old[:-KEEP_BUILDS] if len(old) > KEEP_BUILDS else []:
        shutil.rmtree(BUILDS / str(k), ignore_errors=True)
        (OUT / f"build_{k}.log").unlink(missing_ok=True)


# ---- Serving ----

RELOAD_JS = """// Added by tools/test_server.py: build number, speed, failed-build note, auto-reload.
(() => {
  const mine = window.FDW_BUILD;
  const css = (el, s) => { el.style.cssText = s; return el; };
  const badge = css(document.createElement('div'),
    'position:fixed;left:6px;bottom:6px;z-index:99999;pointer-events:none;' +
    'font:12px/1.4 system-ui,sans-serif;color:#fff;background:rgba(0,0,0,.4);' +
    'padding:1px 7px;border-radius:8px;');
  const note = css(document.createElement('div'),
    'position:fixed;left:50%;top:8px;transform:translateX(-50%);z-index:99999;' +
    'max-width:90vw;font:13px/1.4 system-ui,sans-serif;color:#fff;background:#c0392b;' +
    'padding:6px 12px;border-radius:10px;box-shadow:0 2px 8px rgba(0,0,0,.3);display:none;');
  let reloading = false;
  let said = '', speed = '', frames = 0, since = 0;   // (and how many pictures a second it's drawing)
  const show = (text) => { said = text; badge.textContent = said + speed; };
  function count(now) {
    frames++;
    if (!since || now - since > 5000) { since = now; frames = 0; }
    else if (now - since >= 2000) {
      speed = ' \\u00b7 ' + Math.round(frames * 1000 / (now - since)) + ' fps';
      badge.textContent = said + speed;
      since = now; frames = 0;
    }
    requestAnimationFrame(count);
  }
  async function check() {
    if (reloading) return;
    try {
      const r = await fetch('/__dev/version', { cache: 'no-store' });
      const v = await r.json();
      if (v.build && v.build !== mine) { reload(v.build); return; }
      show('build ' + mine + (v.building ? ' \\u00b7 building\\u2026' : ''));
      note.style.display = v.error ? 'block' : 'none';
      note.textContent = v.error ? v.error + ' (still showing build ' + mine + ')' : '';
    } catch (e) {
      show('build ' + mine + ' \\u00b7 server offline');
    }
    setTimeout(check, CHECK_EVERY_MS);
  }
  function reload(n) {
    reloading = true;
    show('build ' + n + ' ready \\u00b7 saving\\u2026');
    try { if (window.funkyDinoSave) window.funkyDinoSave(); } catch (e) {}
    setTimeout(() => location.reload(), SAVE_WAIT_MS);
  }
  addEventListener('DOMContentLoaded', () => { document.body.append(badge, note); check(); requestAnimationFrame(count); });
})();
""".replace("CHECK_EVERY_MS", str(CHECK_EVERY_MS)).replace("SAVE_WAIT_MS", str(SAVE_WAIT_MS))


def lan_addresses() -> list:
    found = set()
    try:
        for info in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET):
            found.add(info[4][0])
    except OSError:
        pass
    try:   # the address used to reach the network (no data is sent)
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("10.255.255.255", 1))
        found.add(s.getsockname()[0])
        s.close()
    except OSError:
        pass
    return sorted(a for a in found if not a.startswith("127."))


class Handler(http.server.BaseHTTPRequestHandler):
    server_version = "FunkyDinoTest"

    def log_message(self, fmt, *args):   # (quiet: one line per file would flood the log)
        pass

    def send_body(self, body: bytes, ctype: str, cache="no-store", status=200, extra=None):
        self.send_response(status)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", cache)
        for k, v in (extra or {}).items():
            self.send_header(k, v)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def do_HEAD(self):
        self.do_GET()

    def secure(self) -> bool:
        return isinstance(self.connection, ssl.SSLSocket)

    def do_GET(self):
        path = urllib.parse.urlparse(self.path).path
        try:
            if path == "/__dev/version":
                with lock:
                    v = {k: state[k] for k in ("build", "built_at", "building", "error", "error_at")}
                return self.send_body(json.dumps(v).encode(), "application/json")
            if path == "/__dev/reload.js":
                return self.send_body(RELOAD_JS.encode(), "text/javascript; charset=utf-8")
            if path == "/status":
                return self.send_body(status_page().encode(), "text/html; charset=utf-8")
            if path in ("/https", "/https/"):
                return self.send_body(https_page(self.headers.get("Host", ""), self.secure()).encode(),
                                      "text/html; charset=utf-8")
            if path == "/__dev/" + local_https.CA_DOWNLOAD.name:
                cert = local_https.ca_download()
                if not cert:
                    return self.send_body(b"Not found", "text/plain", status=404)
                return self.send_body(cert, "application/x-x509-ca-cert")
            with lock:
                n = state["build"]
                etags = dict(state["etags"])
            if not n:
                return self.send_body(waiting_page().encode(), "text/html; charset=utf-8")
            name = "index.html" if path in ("/", "") else urllib.parse.unquote(path.lstrip("/"))
            parts = name.split("/")
            if "\\" in name or len(parts) > 2 or any(not x or x.startswith(".") for x in parts):
                return self.send_body(b"Not found", "text/plain", status=404)
            f = BUILDS / str(n) / name
            if not f.is_file():
                return self.send_body(b"Not found", "text/plain", status=404)
            if name == "index.html":
                page = f.read_text(encoding="utf-8").replace(
                    "</head>", f'<script>window.FDW_BUILD={n};</script>'
                               f'<script src="/__dev/reload.js"></script></head>', 1)
                return self.send_body(page.encode(), "text/html; charset=utf-8")
            etag = '"%s"' % etags.get(name, f"{f.stat().st_mtime_ns}-{f.stat().st_size}")
            ctype = mimetypes.guess_type(name)[0] or "application/octet-stream"
            if self.headers.get("If-None-Match") == etag:
                self.send_response(304)
                self.send_header("ETag", etag)
                self.send_header("Cache-Control", "no-cache")
                self.end_headers()
                return
            self.send_response(200)
            self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(f.stat().st_size))
            self.send_header("Cache-Control", "no-cache")   # keep it, but always ask first
            self.send_header("ETag", etag)
            self.end_headers()
            if self.command != "HEAD":
                with open(f, "rb") as src:
                    shutil.copyfileobj(src, self.wfile, 1 << 20)
        except (ConnectionResetError, ConnectionAbortedError, BrokenPipeError):
            pass   # the device went away mid-download (a reload, a closed tab)


def waiting_page() -> str:
    return ("<!doctype html><meta charset=utf-8><meta name=viewport content='width=device-width'>"
            "<title>Funky Dino World</title><body style='font:16px system-ui;padding:2em'>"
            "<p>🦕 The first build is being made. This page will open the game when it's ready.</p>"
            "<script>setInterval(async()=>{try{const v=await (await fetch('/__dev/version',"
            "{cache:'no-store'})).json();if(v.build)location.reload();}catch(e){}},2000)</script>")


def status_page() -> str:
    with lock:
        s = dict(state)
    when = lambda t: time.strftime("%H:%M:%S on %b %d", time.localtime(t)) if t else "never"
    tail = ""
    if LOG_FILE.exists():
        tail = "\n".join(LOG_FILE.read_text(encoding="utf-8", errors="replace").splitlines()[-30:])
    addrs = "".join(f"<li>http://{a}:{PORT}/" + (f" · secure: https://{a}:{HTTPS_PORT}/" if https["on"] else "")
                    + "</li>" for a in lan_addresses())
    return f"""<!doctype html><meta charset=utf-8><meta name=viewport content="width=device-width">
<meta http-equiv=refresh content=5><title>Test server status</title>
<body style="font:15px/1.5 system-ui;padding:1em 1.5em;max-width:60em">
<h2>🦕 Funky Dino World test server</h2>
<p><b>Live build:</b> {s['build'] or 'none yet'} (made {when(s['built_at'])})<br>
<b>Building now:</b> {'yes' if s['building'] else 'no'}<br>
<b>Last problem:</b> {html.escape(s['error']) or 'none'}</p>
<p><a href="/">Open the game</a> · <a href="/https">🔒 Secure address &amp; installing it as an app</a>
· this page refreshes every 5 s</p>
<p>Addresses on this network:</p><ul>{addrs}</ul>
<p>Recent log:</p><pre style="background:#f4f1ea;padding:.8em;overflow:auto;font-size:13px">{html.escape(tail)}</pre>"""


def https_page(host_header: str, secure: bool) -> str:
    """How to set a device up for the secure address (open /https on it)."""
    host = urllib.parse.urlsplit("//" + host_header).hostname or (lan_addresses() or ["localhost"])[0]
    if ":" in host:
        host = f"[{host}]"
    link = html.escape(f"https://{host}:{HTTPS_PORT}/")
    ca = html.escape(local_https.ca_name() or "Funky Dino World test server CA")
    head = ("<!doctype html><meta charset=utf-8><meta name=viewport content='width=device-width'>"
            "<title>Secure address</title><body style='font:16px/1.5 system-ui;padding:1em 1.3em;max-width:42em'>"
            "<h2>🔒 The secure address</h2>")
    if not https["on"]:
        return head + f"<p>The secure address isn't running on the test computer: {html.escape(https['why'])}</p>"
    done = ("<p style='background:#e3f6e3;padding:.6em .9em;border-radius:10px'>✅ This page came over the secure "
            "address. If your browser showed no warning, this device is all set: open the game and install it "
            "(step 3).</p>") if secure else ""
    box = "background:#f4f1ea;padding:.2em 1em;border-radius:10px;margin:.6em 0"
    btn = ("display:inline-block;background:#2a9d8f;color:#fff;text-decoration:none;padding:.5em 1em;"
           "border-radius:10px;font-weight:600")
    return head + done + f"""
<p>Phones and tablets only install the game as an app from a secure (https) address. For that, each device
needs to trust this test server once, by installing its certificate.</p>
<h3>1. Download the certificate</h3>
<p><a style="{btn}" href="/__dev/{local_https.CA_DOWNLOAD.name}">Download the certificate</a></p>
<p>It's called <b>{ca}</b>.</p>
<h3>2. Install it</h3>
<details style="{box}"><summary><b>iPhone / iPad</b></summary><ol>
<li>Open this page in <b>Safari</b>, tap <i>Download the certificate</i> and then <i>Allow</i>.</li>
<li>Open <b>Settings</b>, tap <i>Profile Downloaded</i> near the top (or <i>General → VPN &amp; Device
Management</i>), then <i>Install</i>.</li>
<li>Then <b>Settings → General → About → Certificate Trust Settings</b> (at the very bottom), and switch on
<b>{ca}</b>.</li></ol></details>
<details style="{box}"><summary><b>Android</b></summary><ol>
<li>Tap <i>Download the certificate</i>.</li>
<li>Open <b>Settings</b> and search for <b>CA certificate</b> (often <i>Security &amp; privacy → More security
settings → Encryption &amp; credentials → Install a certificate → CA certificate</i>; it differs by phone).</li>
<li>Tap <i>Install anyway</i> and pick <b>{local_https.CA_DOWNLOAD.name}</b> from Downloads.</li></ol></details>
<details style="{box}"><summary><b>Windows computer</b></summary><ol>
<li>Download the certificate and open it, then <i>Install Certificate…</i></li>
<li>Pick <i>Current User</i>, then <i>Place all certificates in the following store → Browse → Trusted Root
Certification Authorities</i>, <i>Finish</i>, and <i>Yes</i> to the warning.</li>
<li>Close the browser completely and open it again.</li></ol></details>
<details style="{box}"><summary><b>Mac</b></summary><ol>
<li>Download the certificate and open it: it's added to Keychain Access.</li>
<li>In Keychain Access, double-click <b>{ca}</b>, open <i>Trust</i> and set <i>When using this certificate</i>
to <b>Always Trust</b>.</li></ol></details>
<h3>3. Open the secure address and install the game</h3>
<p><a style="{btn}" href="{link}">{link}</a></p>
<p>No warning means it worked. Then install it: on an <b>iPhone / iPad</b>, Share → <i>Add to Home Screen</i>;
on <b>Android</b>, Chrome's ⋮ menu → <i>Add to Home screen → Install</i>; on a <b>computer</b> (Chrome or Edge),
the install button at the right end of the address bar.</p>
<h3>Good to know</h3>
<ul><li>Each address keeps its own save, so the game at the secure address starts with a new save on each
device.</li>
<li>The certificate only vouches for local names, so it can't be used to pretend to be real websites
like google.com. Its secret half stays on the test computer.</li>
<li>To remove it later: iPhone, <i>Settings → General → VPN &amp; Device Management</i>; Android, search
Settings for <i>User credentials</i>.</li></ul>"""


class Server(http.server.ThreadingHTTPServer):
    # Claim the port for this server alone. (Python's default lets a second
    # server share the port on Windows, and then both answer.)
    allow_reuse_address = sys.platform != "win32"
    daemon_threads = True

    def server_bind(self):
        if sys.platform == "win32":
            self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)
        super().server_bind()


class SecureServer(Server):
    """The same server over https, with the certificate from local_https."""

    def __init__(self, address, handler, certs):
        self.certs = certs
        super().__init__(address, handler)

    def get_request(self):
        sock, address = self.socket.accept()
        # The handshake happens in the connection's own thread (finish_request),
        # so one slow device can't hold up the others.
        return self.certs.context.wrap_socket(sock, server_side=True, do_handshake_on_connect=False), address

    def finish_request(self, request, client_address):
        request.settimeout(CONNECTION_TIMEOUT_S)
        try:
            request.do_handshake()
        except OSError:
            return   # a device that doesn't trust the certificate yet hangs up here: normal
        super().finish_request(request, client_address)

    def handle_error(self, request, client_address):
        err = sys.exc_info()[1]
        if not isinstance(err, OSError):   # (dropped connections are normal; anything else is a bug)
            import traceback
            log("https request failed:\n" + traceback.format_exc())


def start_https() -> None:
    if not local_https.available():
        https["why"] = f"the cryptography package is missing (install it with: {local_https.INSTALL_HINT})."
        log(f"No secure address: {https['why']}")
        return
    certs = local_https.Certificates(lan_addresses, log)
    try:
        certs.refresh()
        server = SecureServer(("0.0.0.0", HTTPS_PORT), Handler, certs)
    except OSError as e:
        https["why"] = f"couldn't open port {HTTPS_PORT} ({e})."
        log(f"No secure address: {https['why']}")
        return
    threading.Thread(target=server.serve_forever, daemon=True).start()
    threading.Thread(target=certs.keep_fresh, daemon=True).start()
    https.update(on=True, why="")


def main() -> None:
    BUILDS.mkdir(parents=True, exist_ok=True)
    try:
        server = Server(("0.0.0.0", PORT), Handler)
    except OSError:
        log(f"Port {PORT} is already in use (is a test server already running?). Not starting another.")
        return
    load_state()
    start_https()
    threading.Thread(target=watch, daemon=True).start()
    log(f"Test server running. Live build: {state['build'] or 'none yet'}.")
    for a in lan_addresses() or ["<this computer's address>"]:
        log(f"  Open on any device on this network: http://{a}:{PORT}/   (status: /status)")
        if https["on"]:
            log(f"  Secure, installable as an app: https://{a}:{HTTPS_PORT}/   (set a device up once: /https)")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        log("Test server stopped.")


if __name__ == "__main__":
    try:
        main()
    except Exception:   # (when it runs hidden, the log is the only place to see what went wrong)
        import traceback
        log("The test server crashed:\n" + traceback.format_exc())
        raise
