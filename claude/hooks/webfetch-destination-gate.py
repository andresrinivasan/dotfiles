#!/usr/bin/env python3
"""PreToolUse hook: gate WebFetch on where the request goes.

Exfiltration needs a destination the attacker can read. A fetch to a host whose
request logs only its operator sees cannot leak anything useful, whatever the
URL carries, so those hosts are allowed without a prompt. Every other host
prompts, auto mode included. Permission rules can't express this: `ask` is
checked before `allow`, so a bare `WebFetch` in `ask` would also prompt for the
allowlisted hosts.

Decision:
  allow  http(s) URL whose host is exactly an ALLOWED_HOSTS entry, with no
         userinfo and no explicit port
  ask    anything else, including anything this hook cannot parse

What belongs in ALLOWED_HOSTS: first-party docs and vendor sites where only the
operator sees request logs and writes the content. What does not: hosts where
users control content or can see traffic (github.com, raw.githubusercontent.com,
*.github.io, S3, gumroad, pastebins, URL shorteners), and one-off sites. The
match is exact, so each subdomain needs its own entry.

The URL's path and query are not inspected. Data can be hidden in a URL in ways
no filter catches, so a payload check could only add prompts, never safely
remove them.

The host is matched against the raw netloc, not a parsed hostname, and URLs
containing a backslash, whitespace, or control character are refused. Parsers
disagree on those (WHATWG treats `\\` as `/`), and the hook must not read a
different host than the one WebFetch connects to. WebFetch upgrades http to
https and returns cross-host redirects to the agent rather than following them,
so a redirect target comes back through this hook as a new call.

Fails closed: any internal error returns ask. A crash or timeout of the hook
process itself is handled by `"onFailure": "block"` in settings.json.
"""

import json
import sys
from urllib.parse import urlsplit

WEBFETCH = "WebFetch"

ALLOWED_HOSTS = {
    # Claude Code docs
    "code.claude.com",
    # AWS docs
    "docs.aws.amazon.com",
    # VS Code docs
    "code.visualstudio.com",
    # OpenRouter docs and pricing
    "openrouter.ai",
    # Espressif docs and datasheets
    "docs.espressif.com",
    "documentation.espressif.com",
    "www.espressif.com",
}


def decide(decision: str, reason: str) -> None:
    json.dump(
        {
            "hookSpecificOutput": {
                "hookEventName": "PreToolUse",
                "permissionDecision": decision,
                "permissionDecisionReason": reason,
            }
        },
        sys.stdout,
    )


def check_url(url: str):
    """Return (ok, detail) for a WebFetch url."""
    if "\\" in url or any(ord(ch) <= 0x20 or ord(ch) == 0x7F for ch in url):
        return False, "URL contains a backslash, whitespace, or control character"
    parts = urlsplit(url)
    if parts.scheme.lower() not in ("http", "https"):
        return False, f"scheme {parts.scheme!r} is not http(s)"
    # An exact netloc match also rules out userinfo (`user@host`) and ports.
    host = parts.netloc.lower().rstrip(".")
    if host in ALLOWED_HOSTS:
        return True, host
    return False, f"{parts.netloc or 'no host'} is not on the allowlist"


def main() -> int:
    try:
        payload = json.load(sys.stdin)
        if payload.get("tool_name") != WEBFETCH:
            return 0  # not ours; no decision

        ok, detail = check_url((payload.get("tool_input") or {})["url"])
        if ok:
            decide("allow", f"WebFetch to allowlisted host ({detail})")
        else:
            decide("ask", f"WebFetch destination needs approval: {detail}")
    except Exception as exc:  # fail closed
        decide("ask", f"webfetch-destination-gate could not analyse this call ({exc!r})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
