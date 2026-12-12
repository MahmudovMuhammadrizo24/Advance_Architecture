# P02 – Watch a process live

OS introduction, kernels and process lifecycle (practice), in Dart.

| Path | Contents |
|---|---|
| [Worksheet.md](Worksheet.md) | All eight answer sections: boundary path, observation, creation comparison, lifecycle, changed code, ADR and reflection |
| [starter/](starter/) | `parent.dart` starts the child with `Process.start` and waits; `child.dart` uses the CPU, waits for Enter, writes a file and exits with code 7 |
| [output/child-result.txt](output/child-result.txt) | Synthetic output from the last (changed-code) run |
| [evidence/](evidence/) | Terminal output from each run and the process-tree snapshot |

## Run it

```text
cd P02
dart starter/parent.dart
```

Wait for `CHILD: press Enter...`, look at the processes from a second terminal, then press Enter:

```powershell
Get-CimInstance Win32_Process | Where-Object { $_.Name -like 'dart*' } | Select-Object ProcessId, ParentProcessId, Name, ThreadCount
```

On Linux/macOS use `ps -o pid,ppid,stat,nlwp,rss,comm -p <PID>` instead.

## Main finding

On Windows, Dart 3.14's `dart.exe` is a launcher that starts `dartvm.exe`. One parent and one child are therefore **four** processes, and the child PID the parent sees (the launcher) is not the PID the child prints (the VM). See Worksheet section 2.

There is no `fork()` comparison script: Dart does not expose `fork`/`exec`, so section 4 compares the observed Windows behaviour with POSIX from documentation.
