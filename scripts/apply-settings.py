#!/usr/bin/env python3
"""Apply managed Orca settings from JSON to the local profile-state database.

Orca stores global settings in the `settings` document of profile-state.db as
compact JSON. This script merges only the keys present in the config file,
keeps all other settings untouched, verifies the document content hash, and
creates a SQLite backup before writing.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import sqlite3
import sys
import time
import uuid
from pathlib import Path

DEFAULT_CONFIG = Path(__file__).resolve().parent.parent / "configs" / "orca" / "orca-settings.json"


def default_db_path() -> Path:
    home = Path.home()
    mac_path = (
        home
        / "Library"
        / "Application Support"
        / "orca"
        / "profiles"
        / "local-default"
        / "profile-state.db"
    )
    if mac_path.exists():
        return mac_path
    return mac_path


def is_orca_running() -> bool:
    runtime_file = Path.home() / "Library" / "Application Support" / "orca" / "orca-runtime.json"
    if not runtime_file.exists():
        return False
    try:
        runtime = json.loads(runtime_file.read_text(encoding="utf-8"))
        pid = int(runtime["pid"])
    except (ValueError, KeyError, json.JSONDecodeError, OSError):
        return False
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    return True


def expand_placeholders(value: object) -> object:
    if isinstance(value, str):
        return os.path.expandvars(value)
    if isinstance(value, list):
        return [expand_placeholders(item) for item in value]
    if isinstance(value, dict):
        return {key: expand_placeholders(item) for key, item in value.items()}
    return value


def compact_json(value: object) -> str:
    return json.dumps(value, separators=(",", ":"), ensure_ascii=False)


def short(value: object, limit: int = 120) -> str:
    text = compact_json(value)
    return text if len(text) <= limit else text[: limit - 3] + "..."


def backup_database(source: sqlite3.Connection, db_path: Path) -> Path:
    stamp = time.time_ns() // 1_000_000
    suffix = uuid.uuid4().hex[:8]
    backup_path = db_path.with_name(f"{db_path.name}.backup.{stamp}-{suffix}.db")
    target = sqlite3.connect(str(backup_path))
    try:
        source.backup(target)
    finally:
        target.close()
    try:
        backup_path.chmod(0o600)
    except OSError:
        pass
    return backup_path


def main() -> int:
    parser = argparse.ArgumentParser(description="Apply managed Orca settings")
    parser.add_argument(
        "--config",
        default=str(DEFAULT_CONFIG),
        help="Path to the managed settings JSON file",
    )
    parser.add_argument(
        "--db",
        default=os.environ.get("ORCA_PROFILE_STATE_DB", str(default_db_path())),
        help="Path to Orca profile-state.db",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Show changes without writing or creating a backup",
    )
    parser.add_argument(
        "--force",
        action="store_true",
        help="Write even if Orca appears to be running (may be overwritten on next settings change)",
    )
    parser.add_argument(
        "--no-backup",
        action="store_true",
        help="Skip the SQLite backup before writing",
    )
    args = parser.parse_args()

    config_path = Path(args.config).expanduser()
    db_path = Path(args.db).expanduser()
    if not config_path.is_file():
        print(f"Config not found: {config_path}", file=sys.stderr)
        return 2
    if not db_path.is_file():
        print(f"Orca profile-state DB not found: {db_path}", file=sys.stderr)
        return 2

    try:
        desired = expand_placeholders(json.loads(config_path.read_text(encoding="utf-8")))
    except json.JSONDecodeError as error:
        print(f"Invalid JSON in {config_path}: {error}", file=sys.stderr)
        return 2
    if not isinstance(desired, dict):
        print("Config must be a JSON object of Orca setting keys", file=sys.stderr)
        return 2

    if not args.dry_run and not args.force and is_orca_running():
        print(
            "Orca appears to be running. Quit Orca before applying, or pass --force "
            "(a running Orca may overwrite these changes on its next settings write).",
            file=sys.stderr,
        )
        return 3

    connection = sqlite3.connect(str(db_path))
    try:
        connection.execute("PRAGMA busy_timeout = 5000")
        row = connection.execute(
            "SELECT payload, revision, content_hash FROM profile_state_documents "
            "WHERE domain = 'settings'"
        ).fetchone()
        if row is None:
            print("No settings document found in profile-state DB", file=sys.stderr)
            return 2

        payload, revision, content_hash = row
        actual_hash = hashlib.sha256(payload.encode("utf-8")).hexdigest()
        if actual_hash != content_hash:
            print(
                "Settings content hash mismatch; refusing to edit an unexpected document",
                file=sys.stderr,
            )
            return 3

        current = json.loads(payload)
        if not isinstance(current, dict):
            print("Settings document is not a JSON object", file=sys.stderr)
            return 2

        merged = dict(current)
        changes: list[tuple[str, object, object]] = []
        for key in sorted(desired):
            old_value = current.get(key)
            new_value = desired[key]
            if old_value != new_value:
                changes.append((key, old_value, new_value))
                merged[key] = new_value

        if not changes:
            print(f"Already up to date: {db_path}")
            return 0

        print(f"Settings changes for {db_path}:")
        for key, old_value, new_value in changes:
            print(f"  {key}: {short(old_value)} -> {short(new_value)}")

        if args.dry_run:
            print("Dry run: no changes written.")
            return 0

        backup_path = None
        if not args.no_backup:
            backup_path = backup_database(connection, db_path)
            print(f"Backup: {backup_path}")

        new_payload = compact_json(merged)
        new_hash = hashlib.sha256(new_payload.encode("utf-8")).hexdigest()
        now_ms = time.time_ns() // 1_000_000
        connection.execute("BEGIN IMMEDIATE")
        connection.execute(
            "UPDATE profile_state_documents SET payload = ?, content_hash = ?, "
            "revision = revision + 1, updated_at = ? WHERE domain = 'settings'",
            (new_payload, new_hash, now_ms),
        )
        connection.commit()

        check = connection.execute("PRAGMA integrity_check").fetchone()
        if not check or check[0] != "ok":
            print(f"SQLite integrity check failed: {check}", file=sys.stderr)
            if backup_path is not None:
                print(f"Restore from backup: {backup_path}", file=sys.stderr)
            return 4

        applied = json.loads(
            connection.execute(
                "SELECT payload FROM profile_state_documents WHERE domain = 'settings'"
            ).fetchone()[0]
        )
        missing = [key for key in desired if applied.get(key) != desired[key]]
        if missing:
            print(f"Verification failed for keys: {', '.join(missing)}", file=sys.stderr)
            return 4

        print(f"Applied {len(changes)} change(s). Restart Orca to load the new settings.")
        return 0
    finally:
        connection.close()


if __name__ == "__main__":
    raise SystemExit(main())
