# P02 Worksheet – Watch a process live

**Student:** _your name_  **Partner:** _partner name_  **Group:** 23-314 SW

**System used:** Windows 11 Home 10.0.26300, Dart SDK 3.14.2 (windows_x64).
**Run type:** Local run. The Enter key was supplied through a pipe (`echo | ...`), not typed in an interactive terminal.
**Evidence files:** [`evidence/`](evidence/), [`output/child-result.txt`](output/child-result.txt)

> ⚠️ PIDs, iteration counts and memory sizes differ on every run. If you run the lab again, replace the numbers below with your own.

---

## 1. Boundary path (user mode ↔ kernel mode)

```
 USER MODE                                          | KERNEL MODE
 [CPU] child.dart runs boundedCpuWork()             |
       (pure calculation, stays in user mode)       |
 [RAM] synthetic values live in the child's         |
       working memory (child_pid=19400 ...)         |
   │                                                |
   ▼ File.writeAsStringSync(flush: true)            |
     → Windows API (CreateFileW / WriteFile)        |
   ──────────────── system call ───────────────────►| the I/O manager and file system driver check
                                                    | the request and copy the data into the
                                                    | system file cache
   ◄──────────────── write returns ─────────────────| (flush: true asks for it to be written out,
   │                                                |  but disks can still cache it)
   ▼ process exits → its RAM is released            |
 [STORED FILE] output/child-result.txt can be reopened later (type output\child-result.txt)
```

**Why saving a file differs from preserving process memory:** a process's RAM disappears when the process exits, so the `iterations` variable is gone after exit. The file was handed to the kernel's file system and can be reopened after the process ends. A successful write does **not** fully prove the data would survive a power loss: the disk itself may still be caching it.

## 2. Process observation (child waiting for input)

Command (second shell): `Get-CimInstance Win32_Process | Where-Object { $_.Name -like 'dart*' }` ([evidence/process-observation.txt](evidence/process-observation.txt))

| PID | Parent PID | Name | Threads | Working set | Role |
|---|---|---|---|---|---|
| 18868 | 8408 | dart.exe | 4 | 8,344 KB | Launcher for `dart starter/parent.dart` |
| 17656 | 18868 | dartvm.exe | 8 | 194,444 KB | **Parent program** (`parent.dart` runs here) |
| 2136 | 17656 | dart.exe | 4 | 9,108 KB | Launcher started by `Process.start` |
| 19400 | 2136 | dartvm.exe | 11 | 196,924 KB | **Child program** (`child.dart` runs here) |

**Surprise (observed):** the parent printed `child PID is 2136`, but the child printed `PID=19400`. In Dart 3.14 on Windows, `dart.exe` is only a small launcher: it starts `dartvm.exe`, which runs the program, and waits for it. So `Process.start` created the launcher, and the launcher created the real child. Four processes exist, not two.

**Observation vs inference:** *observed:* the four processes, their parent IDs, thread counts and working sets. *Inferred:* the child VM was blocked on `stdin.readLineSync()` (Windows has no simple `STAT` column like `ps`, so the waiting state was not seen directly). The query is only a snapshot; the state can change right after it.

**Dart has no `getppid()`.** The parent passes its PID in the `P02_PARENT_PID` environment variable, which the child prints. That is a value the parent *claims*; the real parent ID comes from the OS query above (19400's parent is 2136, not 17656).

## 3. Finished run and saved file

```
PARENT: exitCode completed; child exit code was 7.
PARENT: non-zero is intentional in this lab; the parent reports it and exits normally.
```
The launcher passed the child VM's exit code (7) through to the parent unchanged. `output/child-result.txt` contained `child_pid=19400`, `parent_pid=17656`, `os=windows` and `requested_exit_code=7`, which are synthetic values only ([evidence/child-result-run1.txt](evidence/child-result-run1.txt)).

## 4. Process creation: POSIX vs Windows

**I ran it on Windows only.** Dart does not expose `fork()` or `exec()`, so the old POSIX script has no Dart version. The POSIX column is from documentation, not from a run.

| Step | Windows (observed, Dart `Process.start`) | POSIX (documentation) |
|---|---|---|
| Create | `CreateProcessW` creates a new, empty process and loads `dart.exe` in one call. New PID 2136 | `fork()` copies the parent; the child gets a new PID |
| Load program | Done by the same call. The launcher then makes one more process for `dartvm.exe` (PID 19400) | Child calls `exec()`, which replaces its image but keeps its PID |
| Wait / reap | `await child.exitCode`. Underneath: wait on the process handle, then `GetExitCodeProcess` → 7 | `waitpid()` returns the code and reaps the child (no zombie left) |

`Process.start` is portable. On Linux/macOS the Dart runtime uses fork+exec (or a spawn call) underneath, so the same Dart code works on every OS without ever calling `fork` itself.

## 5. Lifecycle diagram (this run)

```mermaid
stateDiagram-v2
    [*] --> New: Process.start
    New --> Running: scheduled
    Running --> Running: short CPU phase (may switch ready⇄running many times)
    Running --> Waiting: stdin.readLineSync()
    Waiting --> Running: Enter received
    Running --> Exited: exit(7)
    Exited --> Collected: parent awaits exitCode
    Collected --> [*]
```

- **Ready:** able to run. **Running:** currently using a CPU. **Waiting/blocked:** cannot continue until an event (here, input).
- Print order in the terminal does not prove the exact order the kernel scheduled CPU time.
- Windows has no zombie state, but an exited process object stays in the kernel while someone holds a handle to it, so the exit code can still be read. On POSIX the child is a zombie between *Exited* and the parent's `wait`.

## 6. Changed-code result

| | |
|---|---|
| **Change** | `exitCodeValue = 7` → `0`, and `cpuSeconds = 0.75` → `1.50` |
| **Prediction** | The parent will report code 0. The CPU phase will last twice as long, so there will be about twice as many loop iterations |
| **Actual** | `PARENT: exitCode completed; child exit code was 0.` and `requested_exit_code=0` in the output file. Iterations went from 6,917,879 to 13,063,451 (≈1.9×) ([evidence/run3-changed-exit0.txt](evidence/run3-changed-exit0.txt)) |
| **Verdict** | Prediction confirmed. Slightly under 2× because each loop also reads the stopwatch and the CPU is shared with other programs |
| **Restored** | Values set back to 7 and 0.75 in `starter/child.dart` |

## 7. Provisional runtime ADR

- **Decision (provisional):** use **Dart** (SDK 3.14) for the course project.
- **Reason:** the same SDK runs on Windows, macOS and Linux, `dart test` and `dart analyze` are built in, and P01's model is already in Dart.
- **Evidence:** observed in this lab: `dart` 3.14.2 runs on this Windows 11 laptop and `Process.start` started, watched and collected a child process. *Still to verify:* every teammate's OS, the class-agreed version, and a PostgreSQL driver for Dart on each OS.
- **Consequence:** one toolchain (`dart` CLI) and one command to run tests for everyone.
- **Trade-off:** Dart hides OS details. There is no `fork`, no `getppid`, and on Windows `dart.exe` adds an extra launcher process, so the PID the parent sees is not the PID of the running Dart program.
- **Supporting decision:** the parent awaits the child's exit code before reporting, so it reports the real result and leaves no child running behind it. On Ctrl+C it ends only its own child.

## 8. Roles, peer check and exit reflection

| | |
|---|---|
| **Operator (Steps 1–5)** | _name_ |
| **Observer (Steps 1–5)** | _name_ |
| **Swapped (Step 8)** | Former observer ran the changed code and explained that the parent waits on `await child.exitCode` |
| **Peer check correction** | _one specific detail your partner corrected_ |

**Exit reflection (write in your own words):**
- One thing I can now explain: _…_
- One question for the next lesson: _…_
