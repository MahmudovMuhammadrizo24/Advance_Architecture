"""POSIX-only comparison: fork(), then execv() in the child, then waitpid() in the parent."""

from __future__ import annotations

import os
import sys
from pathlib import Path


def main() -> int:
    if not hasattr(os, "fork"):
        print("This platform has no fork(); use the supplied POSIX trace instead.", file=sys.stderr)
        return 1

    child_path = Path(__file__).with_name("child.py")
    print(f"PARENT: PID={os.getpid()} calling fork()", flush=True)
    pid = os.fork()
    if pid == 0:
        # Child: same PID from here on, but execv replaces the program image with child.py.
        os.execv(sys.executable, [sys.executable, "-u", str(child_path)])
    print(f"PARENT: fork() returned child PID {pid}; calling waitpid()", flush=True)
    _, status = os.waitpid(pid, 0)  # reaps the child so it does not stay a zombie
    print(f"PARENT: waitpid() returned; child exit code was {os.waitstatus_to_exitcode(status)}.", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
