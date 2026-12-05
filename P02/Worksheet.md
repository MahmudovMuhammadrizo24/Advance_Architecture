# P02 Worksheet – Watch a process live

**Student:** _your name_  **Partner:** _partner name_  **Group:** 23-314 SW

**System used:** Linux 6.18 (cloud Linux sandbox), Python 3.13.18.
**Run type:** Local run. The Enter key was supplied through a pipe (`echo | ...`), not typed in an interactive terminal.
**Evidence files:** [`evidence/`](evidence/), [`output/child-result.txt`](output/child-result.txt)

> ⚠️ If you run the lab on your own computer (Windows: `py -3 starter\parent.py`), replace the PIDs and measurements below with your own values. IDs and numbers differ on every run.

---

## 1. Boundary path (user mode ↔ kernel mode)

```
 USER MODE                                        | KERNEL MODE
 [CPU] child.py runs bounded_cpu_work()           |
       (pure calculation, stays in user mode)     |
 [RAM] synthetic values live in the child's       |
       working memory (child_pid=169 ...)         |
   │                                              |
   ▼ Python write_text() → OS interface (write()) |
   ──────────────── system call ─────────────────►| filesystem services check the request,
                                                  | copy data into the kernel page cache
   ◄──────────────── write returns ───────────────| (may still be buffered, not yet on disk)
   │                                              |
   ▼ process exits → its RAM is released          |
 [STORED FILE] output/child-result.txt can be reopened later (cat output/child-result.txt)
```

**Why saving a file differs from preserving process memory:** a process's RAM disappears when the process exits, so the `iterations` variable is gone after exit. The file was handed to the kernel's filesystem services and can be reopened after the process ends. A successful `write` can still be buffered in memory, so it does **not** prove the data would survive a power loss.

## 2. Process observation (child waiting for input)

Command (Terminal B): `ps -o pid,ppid,stat,%cpu,vsz,rss,nlwp,comm -p 169`

| Field | Value | Meaning |
|---|---|---|
| PID | 169 | Child process ID |
| PPID | 167 | Parent = `parent.py` (matches `CHILD: PID=169 PPID=167`) |
| STAT | `S` | Sleeping: waiting for an event (input) |
| %CPU | 38.1 | Average over its short life, mostly from the earlier 0.75 s CPU phase |
| VSZ | 37,320 KB | Virtual memory size |
| RSS | 13,352 KB | Physical RAM actually in use |
| NLWP | 1 | Number of threads |
| Open fds | 3 | stdin, stdout, stderr (paths not copied) |

**Observation vs inference:** *observed:* STAT was `S` while the prompt was waiting. *Inferred:* the child was blocked on `input()`. The state could change immediately, and `ps` shows only a snapshot.

## 3. Finished run and saved file

```
PARENT: wait() returned; child exit code was 7.
PARENT: non-zero is intentional in this lab; the parent reports it and exits normally.
```
`output/child-result.txt` contained `child_pid=169`, `parent_pid=167`, `platform=Linux` and `requested_exit_code=7`, which are synthetic values only.

## 4. Process creation: POSIX vs Windows

**I ran it:** `python3 starter/fork_exec_wait.py` (Linux).

| Step | POSIX (observed) | Windows |
|---|---|---|
| Create | `fork()` copies the parent; it returned child PID 189 to the parent (PID 187) | No `fork()`. `CreateProcess` creates a new process and loads the program in one call |
| Load program | Child calls `execv()`, which replaces its image with `child.py` but keeps PID 189 | Done by `CreateProcess` |
| Wait / reap | `waitpid()` returned exit code 7 and reaped the child (no zombie left) | `WaitForSingleObject` + `GetExitCodeProcess` |

`subprocess.Popen` in `parent.py` is portable. It may use `posix_spawn`, fork+exec or `CreateProcess` depending on the platform, so it is **not** "always fork".

## 5. Lifecycle diagram (this run)

```mermaid
stateDiagram-v2
    [*] --> New: Popen
    New --> Running: scheduled
    Running --> Running: short CPU phase (may switch runnable⇄running many times)
    Running --> Waiting: input()
    Waiting --> Running: Enter pressed
    Running --> Exited: return EXIT_CODE (7)
    Exited --> Reaped: parent wait()
    Reaped --> [*]
```

- **Runnable/ready:** able to run. **Running:** currently using a CPU. **Waiting/blocked:** cannot continue until an event (here, input).
- Print order in the terminal does not prove the exact order the kernel scheduled CPU time.
- Between *Exited* and *Reaped* a POSIX child is a zombie: its exit status is kept until the parent calls `wait`.

## 6. Changed-code result

| | |
|---|---|
| **Change** | `EXIT_CODE = 7` → `0`, and `CPU_SECONDS = 0.75` → `1.50` |
| **Prediction** | Parent will report code 0. The CPU phase will last longer, so there will be about twice as many loop iterations |
| **Actual** | `PARENT: wait() returned; child exit code was 0.` and `requested_exit_code=0` in the output file. Iterations went from 10,168,342 to 20,567,228 (≈2×) |
| **Verdict** | Prediction confirmed |
| **Restored** | Values set back to 7 and 0.75 in `starter/child.py` |

## 7. Provisional runtime ADR

- **Decision (provisional):** use **C#/.NET** for the future enrollment project, unless the lecturer agrees on Java.
- **Reason:** the team has mixed Windows/macOS/Linux laptops, and the .NET SDK is free and cross-platform on all three.
- **Evidence:** C#/.NET is named in the course context as a possible tool. *Still to verify:* the class-agreed version, IDE support on every teammate's laptop, and whether the database driver (e.g. PostgreSQL) works on each OS.
- **Consequence:** one toolchain (`dotnet` CLI) and one build command for everyone, and the same process/thread APIs on each OS.
- **Trade-off:** teammates who know Java must learn C#. Some OS-specific behaviour (e.g. there is no `fork` on Windows) still differs underneath the runtime.
- **Supporting decision:** the parent waits for its child before reporting, so that it reports the real exit code and reaps the child, leaving no zombie or orphan behind.

## 8. Roles, peer check and exit reflection

| | |
|---|---|
| **Operator (Steps 1–5)** | _name_ |
| **Observer (Steps 1–5)** | _name_ |
| **Swapped (Step 8)** | Former observer ran the changed code and explained that the parent waits in `wait()` |
| **Peer check correction** | _one specific detail your partner corrected_ |

**Exit reflection (write in your own words):**
- One thing I can now explain: _…_
- One question for the next lesson: _…_
