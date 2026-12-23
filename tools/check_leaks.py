"""Looks for private things in the commits GitHub doesn't have yet.

The repository is public, so this runs before every push:
    python tools/check_leaks.py            # commits not on GitHub yet
    python tools/check_leaks.py --all      # the whole history
    python tools/check_leaks.py --install  # also run by itself before each git push

It checks each commit on its own (something added in one commit and removed
in the next would still be public): who it's from, its message, file names,
and everything inside each new version of a file, pictures and models too.
It ends with "NO LEAKS FOUND" or a list, and an exit code of 1.

Words that must never be public can't be listed here (this file is public).
They go in .git/private_words.txt, one per line: git never uploads that.
"""
import pathlib
import re
import subprocess
import sys

NOREPLY = "@users.noreply.github.com"
OK_EMAILS = ("noreply@anthropic.com", "noreply@github.com", "git@github.com")
OK_ADDRESSES = ("10.255.255.255",)   # (test_server.py's way of finding this PC's address)
BIG = 95 * 1024 * 1024               # GitHub refuses files of 100 MB and up

# Checked in text and in the bytes of pictures and models.
SECRETS = {
    "a private key": rb"-----BEGIN [A-Z ]*PRIVATE KEY-----",
    "a GitHub token": rb"\b(?:gh[pousr]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{40})",
    "an API key": rb"\b(?:sk-ant-[A-Za-z0-9_-]{20}|sk-[A-Za-z0-9]{40}|AKIA[0-9A-Z]{16}\b|AIza[0-9A-Za-z_-]{35}|xox[abprs]-[0-9A-Za-z-]{20})",
    "a Claude link": rb"claude\.ai/(?:artifact|share|chat|code)/[A-Za-z0-9_-]{8}",
}
# Checked in text only (random bytes in a picture can look like these).
TEXT = {
    "an email address": rb"[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.(?:com|net|org|edu|gov|io|me|co|uk|ca|us|dev|app)\b",
    "an address on the home network": rb"(?<![\d.])(?:10\.\d{1,3}|192\.168|172\.(?:1[6-9]|2\d|3[01]))\.\d{1,3}\.\d{1,3}(?![\d.])",
    "a password or key": rb"(?i)\b(?:password|passwd|secret|api_?key|access_?token)\b[\"']?\s*[:=]\s*[\"'][^\"'\s]{8,}[\"']",
    "a phone number": rb"(?<![\w.])(?:\+1[ .-])?\(?\d{3}\)?[ .-]\d{3}[ .-]\d{4}(?![\w.])",
}
NAMES = re.compile(r"(?i)\.(?:pem|key|p12|pfx|psd|env)$|(?:^|/)(?:\.env[^/]*|id_rsa[^/]*|credentials[^/]*|secrets?\.[^/]*|(?:test_)?save\.json|settings\.local\.json)$|(?:^|/)tools/certs/|chat_history")


def git(*args, data=None) -> bytes:
    run = subprocess.run(["git", *args], input=data, capture_output=True)
    if run.returncode:
        sys.exit("LEAK CHECK FAILED TO RUN: " + run.stderr.decode("utf-8", "replace").strip())
    return run.stdout


def private_words() -> list:
    p = pathlib.Path(git("rev-parse", "--git-common-dir").decode().strip()) / "private_words.txt"
    if not p.exists():
        print("(note: no .git/private_words.txt on this computer, so no private words are checked)")
        return []
    return [w.strip().lower().encode() for w in p.read_text("utf-8").splitlines() if w.strip()]


def look(data: bytes, words: list) -> list:
    """What's private in here: [(what, where)]. Never repeats the find itself."""
    found = []
    text = b"\0" not in data[:8000]

    def at(i: int) -> str:
        return f"line {data.count(10, 0, i) + 1}" if text else "inside the file"

    low = data.lower()
    for w in words:
        i = low.find(w)
        if i >= 0:
            found.append(("a private word", at(i)))
    for what, pattern in {**SECRETS, **(TEXT if text else {})}.items():
        for m in re.finditer(pattern, data):
            hit = m.group().decode("ascii", "replace")
            if what == "an email address" and (hit.endswith(NOREPLY) or hit in OK_EMAILS):
                continue
            if hit in OK_ADDRESSES:
                continue
            found.append((what, at(m.start())))
    return found


def photo_place(data: bytes) -> bool:
    """Whether a picture says where it was taken."""
    if data[:3] != b"\xff\xd8\xff" and data[:4] not in (b"\x89PNG", b"RIFF"):
        return False
    try:
        import io
        from PIL import Image
        return bool(Image.open(io.BytesIO(data)).getexif().get_ifd(0x8825))
    except ImportError:
        return b"GPSLatitude" in data
    except Exception:
        return False


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if "--install" in sys.argv:
        hook = pathlib.Path(git("rev-parse", "--git-path", "hooks").decode().strip()) / "pre-push"
        hook.write_text("#!/bin/sh\n# Stops a push that would make something private public.\n"
                        "exec python tools/check_leaks.py --push </dev/null\n", "utf-8", newline="\n")
        hook.chmod(0o755)
        print(f"Installed: {hook}")
        return 0
    which = ["--branches", "--tags"] + ([] if "--all" in sys.argv else ["--not", "--remotes=origin"])
    commits = git("rev-list", "--reverse", *which).decode().split()
    words, problems, seen = private_words(), [], set()
    for c in commits:
        short = c[:7]
        who = git("log", "-1", "--format=%ae%n%ce", c).decode().split()
        if any(not e.endswith(NOREPLY) and e not in OK_EMAILS for e in who):
            problems.append(f"{short}: it carries an email that isn't GitHub's private one")
        for what, _ in look(git("log", "-1", "--format=%an%n%cn%n%B", c), words):
            problems.append(f"{short}: {what} in its name or message")
        # Every file it adds or changes, compared with each parent (-m).
        raw = git("diff-tree", "-r", "-m", "-z", "--root", "--no-renames", "--no-commit-id", "--diff-filter=d", c).split(b"\0")
        for info, path in zip(raw[::2], raw[1::2]):
            blob, name = info.split()[3].decode(), path.decode("utf-8", "replace")
            if (blob, name) in seen:
                continue
            seen.add((blob, name))
            if NAMES.search(name):
                problems.append(f"{short}: {name}: this kind of file shouldn't be public")
            if any(w in name.lower().encode() for w in words):
                problems.append(f"{short}: a private word in a file name")
            data = git("cat-file", "blob", blob)
            if len(data) > BIG:
                problems.append(f"{short}: {name}: too big for GitHub ({len(data) >> 20} MB)")
            for what, where in look(data, words):
                problems.append(f"{short}: {name}: {what} ({where})")
            if photo_place(data):
                problems.append(f"{short}: {name}: the picture says where it was taken")
    print(f"Checked {len(commits)} commit(s), {len(seen)} new file version(s).")
    if problems:
        print("POSSIBLE LEAKS:\n  " + "\n  ".join(dict.fromkeys(problems)))
        return 1
    print("NO LEAKS FOUND")
    return 0


if __name__ == "__main__":
    sys.exit(main())
