#!/usr/bin/env python3
"""Minimal LSP completion server for user snippets in Helix.

Helix 25.07 only expands snippets with tabstops when they come from an LSP
completion item (insertTextFormat = Snippet). This server reads snippets from
snippets.toml next to this file and returns them as completion items; Helix
does the actual insertion and tabstop handling.

Only the Python standard library is required (Python 3.11+ for tomllib).
"""

from __future__ import annotations

import json
import os
import re
import sys
import tomllib

HERE = os.path.dirname(os.path.abspath(__file__))
SNIPPETS_FILE = os.path.join(HERE, "snippets.toml")

# A word, optionally starting with . or # so CSS ".class" / "#id" work too.
WORD_RE = re.compile(r"[.#]?[A-Za-z0-9_-]+$")

LANGUAGE_ALIASES = {
    "cpp": "cpp",
    "c++": "cpp",
    "css": "css",
    "py": "python",
    "python3": "python",
}


def load_snippets() -> dict:
    try:
        with open(SNIPPETS_FILE, "rb") as fh:
            return tomllib.load(fh)
    except Exception as exc:  # noqa: BLE001 - report and keep the LSP alive
        print(f"cmakep-snippets: cannot load {SNIPPETS_FILE}: {exc}", file=sys.stderr)
        return {}


SNIPPETS = load_snippets()
SNIPPETS_MTIME = os.path.getmtime(SNIPPETS_FILE) if os.path.exists(SNIPPETS_FILE) else None
DOCUMENTS: dict[str, dict[str, str]] = {}


def refresh_snippets() -> None:
    """Reload snippets.toml when it changes, so no restart is needed."""
    global SNIPPETS, SNIPPETS_MTIME
    try:
        mtime = os.path.getmtime(SNIPPETS_FILE)
    except OSError:
        return
    if mtime != SNIPPETS_MTIME:
        SNIPPETS = load_snippets()
        SNIPPETS_MTIME = mtime


def read_message():
    headers: dict[str, str] = {}
    while True:
        line = sys.stdin.buffer.readline()
        if not line:
            return None
        if line in (b"\r\n", b"\n"):
            break
        key, _, value = line.decode("ascii", "replace").partition(":")
        headers[key.strip().lower()] = value.strip()

    try:
        length = int(headers.get("content-length", "0"))
    except ValueError:
        return None
    if length <= 0:
        return None

    body = sys.stdin.buffer.read(length)
    if not body:
        return None
    return json.loads(body.decode("utf-8"))


def send(payload: dict) -> None:
    data = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    sys.stdout.buffer.write(f"Content-Length: {len(data)}\r\n\r\n".encode("ascii"))
    sys.stdout.buffer.write(data)
    sys.stdout.buffer.flush()


def respond(msg_id, result) -> None:
    send({"jsonrpc": "2.0", "id": msg_id, "result": result})


def word_before(text: str, line: int, character: int) -> str:
    lines = text.split("\n")
    if line < 0 or line >= len(lines):
        return ""
    prefix = lines[line][:character]
    match = WORD_RE.search(prefix)
    return match.group(0) if match else ""


def language_key(language_id: str) -> str:
    language_id = (language_id or "").lower()
    return LANGUAGE_ALIASES.get(language_id, language_id)


def completions(params: dict) -> list[dict]:
    doc = DOCUMENTS.get(params["textDocument"]["uri"])
    if not doc:
        return []

    position = params["position"]
    word = word_before(doc["text"], position["line"], position["character"])
    if not word:
        return []

    refresh_snippets()
    table = SNIPPETS.get(language_key(doc.get("languageId", "")), {})
    items: list[dict] = []
    for prefix, entry in table.items():
        if not prefix.startswith(word):
            continue
        body = entry.get("body")
        if body is None:
            continue
        items.append(
            {
                "label": prefix,
                "kind": 15,  # CompletionItemKind.Snippet
                "detail": entry.get("description", ""),
                "filterText": prefix,
                "insertText": body,
                "insertTextFormat": 2,  # InsertTextFormat.Snippet
                "sortText": "0" + prefix,
            }
        )
    return items


def main() -> None:
    while True:
        message = read_message()
        if message is None:
            return

        method = message.get("method")
        msg_id = message.get("id")
        params = message.get("params") or {}

        if method == "initialize":
            respond(
                msg_id,
                {
                    "capabilities": {
                        "textDocumentSync": 1,  # full document sync
                        "completionProvider": {
                            "resolveProvider": False,
                            "triggerCharacters": [],
                        },
                    },
                    "serverInfo": {"name": "cmakep-snippets", "version": "1.0.0"},
                },
            )
        elif method == "initialized":
            continue
        elif method == "shutdown":
            respond(msg_id, None)
        elif method == "exit":
            return
        elif method == "textDocument/didOpen":
            doc = params["textDocument"]
            DOCUMENTS[doc["uri"]] = {
                "text": doc.get("text", ""),
                "languageId": doc.get("languageId", ""),
            }
        elif method == "textDocument/didChange":
            uri = params["textDocument"]["uri"]
            changes = params.get("contentChanges") or []
            if uri in DOCUMENTS and changes and "text" in changes[-1]:
                DOCUMENTS[uri]["text"] = changes[-1]["text"]
        elif method == "textDocument/didClose":
            DOCUMENTS.pop(params["textDocument"]["uri"], None)
        elif method == "textDocument/completion":
            respond(msg_id, completions(params))
        elif msg_id is not None:
            # Keep unknown requests from hanging the client.
            respond(msg_id, None)


if __name__ == "__main__":
    main()
