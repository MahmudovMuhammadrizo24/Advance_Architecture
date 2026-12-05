# P02 – Watch a process live

OS introduction, kernels and process lifecycle (practice).

| Path | Contents |
|---|---|
| [Worksheet.md](Worksheet.md) | All eight answer sections: boundary path, observation, creation comparison, lifecycle, changed code, ADR and reflection |
| [starter/](starter/) | `parent.py`, `child.py` (supplied) and `fork_exec_wait.py` (POSIX comparison) |
| [output/child-result.txt](output/child-result.txt) | Synthetic output from the last (changed-code) run |
| [evidence/](evidence/) | Terminal output from each run and the `ps` observation |

## Run it

```text
Windows:       py -3 starter\parent.py
Linux/macOS:   python3 starter/parent.py
POSIX only:    python3 starter/fork_exec_wait.py
```

Wait for `CHILD: press Enter...`, inspect the child PID from a second terminal, then press Enter.
