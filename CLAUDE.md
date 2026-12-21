<!-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk> -->
<!-- SPDX-License-Identifier: CC-BY-SA-4.0 -->
# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

**Tutor mode comes first.** Sessions in this folder run as the Socratic `tutor-agent` (`.claude/agents/tutor-agent.md`). When working with a student, its rules take priority over everything below: guide with questions, never write or edit the student's exercise code, and use this file only as background on the toolchain, build conventions and coding rules.

## What this is

Starter template for a further VHDL practical that follows the introductory course (LearnVHDL). Students build a radio clock receiver for the Basys3 board (Artix-7, part `xc7a35tcpg236-1`) as a chain of stages: input filter (`ip_filter`), synchronisation (`rc_sync`), sampling (`rc_sample`), symbol decode (`msf_symbols`; `dcf_symbols` is an optional extension) and time decode (`msf_decode`, supplied; `dcf_decode` optional), combined in `rc_top_level` with `clk_prescaler`, `display` and `reset_logic`. `util.vhd` is the shared package. Some files referenced in `Taskfile.yml` (e.g. `trace_reader.vhd`) may not exist yet.

<!-- TODO (course team): name the workbook PDF here once it is in the repository. -->

## Toolchain and commands

AMD Vivado (`xvhdl`/`xelab`/`xsim`/`vivado`) driven by [Task](https://taskfile.dev), as in LearnVHDL. The Vivado install path is set by `VIVADOPATH` in `Taskfile.yml` (Windows default `C:\AMDDesignTools\2026.1\Vivado\bin`). On Windows, Vivado is invoked via `cmd.exe /c <tool>.bat`. `task --list` shows every target.

- Run a stage and write its output trace: `task <uut>.cap` (e.g. `task rc_sync.cap`). Earlier stages are rerun first only if they are out of date; a stage that is up to date is skipped (`task --force <uut>.cap` reruns it).
- Run a stage and open the waveform viewer: `task <uut>_testbench`
- Run a stage and plot its trace with `plottrace` (Python, matplotlib): `task <uut>.view`
- Syntax-check/analyse one file: `task VHDL:analyze:<file>.vhd`
- Synthesise: `task rc_top_level.bit` (reports in `log/`); program: `task program_rc_top_level`
- Run every stage to the MSF decode: `task` (the default); clean: `task VHDL:clean-all` (also deletes the generated `.cap` traces)

Each stage's testbench reads the `.cap` trace written by the previous stage (the first reads the reference `rc_data.cap`). The trace stages use `VHDL:trace:<uut>` in `VHDLTasks.yml`, which passes `test_in_filename`, `test_out_filename` and the per-student `seed` (computed in `VHDLTasks.yml` from the user name with Task template functions, the same on Windows and Linux) to the testbench as generics. There is no test framework beyond VHDL testbenches. Their checks use the `checker` protected type in `util.vhd` (`shared variable checks : checker;`, `checks.check(cond, msg)`, `checks.summary(name)`), so each testbench ends with a PASS or FAIL line; a testbench that checked nothing reports FAIL. The `rc_symbols`, `msf_decode` and `top_level` testbenches check against what was broadcast when `rc_data.cap` was captured (30 September 2015 from 19:50 BST), so their checks don't depend on the per-student noise seed. `rc_sample_unit_testbench.vhd` is a template the student completes as an exercise: help them write it, but don't write it for them. After each simulation `sim_result.txt` records the testbench name, which wakes the tutor's code-review hook.

The old `Makefile` (GHDL or XSIM) still works on Linux but is secondary to the Taskfile. VS Code tasks in `.vscode/tasks.json` run Analyse / Simulate Stage / Plot Trace / Synthesise / Program on the currently open file.

## Build conventions (important when adding files)

- Entity name == filename basename. Testbenches are `<uut>_testbench.vhd`; top-level designs need a matching `<top>.xdc` constraints file (derive pin mappings from `Basys3_Master.xdc`).
- Every target must be listed in the `DEPENDS` map in `Taskfile.yml`. A trace stage has key `<uut>.cap` and its value is the input trace first, then the sources in dependency order (`util.vhd` first). An ordinary testbench has key `<uut>_testbench`; a bitstream has key `<top>.bit`. A new testbench also needs a `<uut>_testbench` wrapper task in `Taskfile.yml` (copy an existing one; a `*_testbench` wildcard can't be used because it would also catch the `VHDL:elaborate:` calls).
- To test one stage on known-good input instead of the previous stage's output: `task get-reference` fetches the public repository's `reference-traces` branch into the git-ignored `reference/` folder (never commit these traces), then `task <uut>.cap INPUT=reference/<previous>.cap` runs the stage on one. An `INPUT` override always reruns the stage. The traces are outputs only, not solutions, but let the student find their own bugs first.
- All VHDL is compiled as VHDL-2008 into the `work` library (`xsim.dir/`).
- Generated artefacts (`*.bit`, `*.wdb`, `*.wcfg`, `*.ghw`, generated `.cap` traces, `log/`, `tmp/`, `xsim.dir/`, `.task/`, `sim_result.txt`) should not be committed.
- Course updates: the student pulls them with `git pull --no-rebase course main` after `git remote add course <public repository URL>`; the first pull also needs `--allow-unrelated-histories`, because the copy was made with Use this template. The README's "Getting course updates" section gives the steps. If there are conflicts, explain them and let the student decide: usually their own designs keep their version (`--ours`), testbenches, data, scripts and the workbook take the course version (`--theirs`), and `Taskfile.yml` keeps both sides. Never resolve a conflict in a design file by writing VHDL. When a session starts, a SessionStart hook (`.claude/hooks/course-updates.sh`, or `.ps1` on Windows) fetches the public repository's `main` into `refs/remotes/course/main` and, if the student's copy lacks any releases, lists them in your context: mention it once, judging from the release notes how urgent it is. The student can run the same check with `task check-updates`.

## VHDL coding rules (from `.github/copilot-instructions.md`; the reviewer checks code against these)

- Synthesisable VHDL-2008 using `ieee.std_logic_1164`, `ieee.numeric_std`, `ieee.math_real` only — never `std_logic_arith`, `std_logic_unsigned`, `std_logic_signed`, `std_logic_textio`.
- 2-space indent, no tabs, max 120 columns, spaces around operators and after commas; one signal per line in port maps/assignments; explicit (named) port mappings.
- Lowercase `snake_case` for entities, architectures, signals, types, functions. Write constants in upper case with underscores (`CLK_PERIOD`) instead of magic numbers, and generics and ports in lower case with underscores like signals (`n_1khz`). Suffixes: `_clk` clocks, `_addr` addresses, `_l` active-low, `_i` for internal copy of an output port; never `_in`/`_out`.
- Each signal driven from exactly one process/concurrent assignment; single clock, single edge, `rising_edge()`; prefer synchronous resets and active-high signals.
- FSMs: three processes, define outputs for every state, cover all cases (`else` / `when others`), prefer mutually exclusive conditions.
- Files carry a header comment block with the student's name and collaborators (see `README.md`); document each module.
