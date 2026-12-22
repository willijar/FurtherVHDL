<!-- LTeX: language=en-GB -->

# Digital Systems Design using VHDL: a free follow-on course with videos, exercises and an AI tutor

A free, hands-on course in **structured digital systems design with VHDL**, following on from the
*Learn VHDL and FPGA Design* course. You design, simulate and test a complete
**radio clock receiver** that decodes the time from the MSF time signal, stage by stage, using AMD Vivado, with the
Digilent Basys 3 (AMD Artix-7) as the course board.

**No FPGA board is needed: every practical can be completed and checked in the free Vivado simulator, and the Basys 3
board is optional.** See [Do I need an FPGA board?](#do-i-need-an-fpga-board)

The course has three parts that work together:

* **Video lectures** on YouTube: [watch the playlist](https://www.youtube.com/playlist?list=PLeHsPpw-EkPE)
* **A practical workbook**, [Digital-Systems-Design-Exercises.pdf](Digital-Systems-Design-Exercises.pdf), which
  takes you through each stage of the receiver, and a problem sheet,
  [State-Reachability-Problems.pdf](State-Reachability-Problems.pdf), with the nine exercises from the *State
  Reachability Exercises* video to try on paper before you watch their solutions
* **This repository**, which holds the exercise templates, testbenches, captured radio data, constraints files and
  build scripts, plus an optional Socratic AI tutor that helps you learn without writing your code for you

It is written by Dr John A.R. Williams, who has taught electronic engineering in higher education for more than 30
years.

## Who this course is for

The course is for students and independent learners who have completed LearnVHDL, or who can already:

* write, simulate and synthesise simple VHDL designs;
* design Moore and Mealy state machines, and implement them with the three-process template;
* write a testbench and use the simulator to check a design.

## What you will learn

By the end of the course you will be able to:

1. **Plan** the design of a digital system from a written specification, partitioning it into a hierarchy of
   controllers and datapaths with clearly defined interfaces.
2. **Implement** synthesisable VHDL-2008 designs that work reliably with real asynchronous, noisy and jittery signals,
   and that meet timing on an FPGA.
3. **Check** a design against its specification by writing self-checking testbenches and interpreting test results
   and synthesis reports to locate and correct faults, and use built-in self-test so that a manufactured circuit can
   check itself.
4. **Evaluate** alternative designs, such as hard or soft decisions, state encoding and partitioning, or combinational
   and pipelined logic, against reliability, resource use and timing, and justify the choice made.

## The practical

The receiver is a chain of stages. You build and test each one in turn against real captured radio data, and each
stage reads the output trace of the stage before it:

| Stage | What it does |
| --- | --- |
| `ip_filter` | Synchronises the raw radio input and filters out noise |
| `rc_sync` | Locks on to the start of each second and generates sampling triggers |
| `rc_sample` | Measures how much of each 100 ms slot the signal is high |
| `msf_symbols` | Decides which symbol was sent in each second |
| `msf_decode` | Assembles the symbols into the time and date (supplied) |

Everything can be completed in simulation. Running the finished receiver on a Basys 3 board is optional. The DCF77
stages (`dcf_symbols`, `dcf_decode`) are an optional extension for the German time signal.

A second, shorter practical adds **built-in self-test** to a small adder (`bist`): an LFSR pattern generator and a
signature register that let a manufactured circuit test itself. Its testbench injects all 56 single stuck-at faults
and measures your test's fault coverage.

## The video lectures

The lectures are designed to be watched alongside the workbook, which says which videos to watch before each stage
of the practical. There are 27 videos. Watch them in this order, the order of the
[playlist](https://www.youtube.com/playlist?list=PLeHsPpw-EkPE): each comes just before the stage that needs it.

1. Course Introduction
2. The Claude VHDL Tutor
3. Bridging from LearnVHDL
4. The Practical: a Radio Clock Receiver
5. Structured Design Methods
6. Packages, Procedures and Records
7. VHDL-2008 for Design
8. Advanced Testbenches
9. Metastability
10. Clock-Domain Crossing
11. Practical: the ip_filter Stage
12. Synchronisation and Jitter
13. Practical: the rc_sync Stage
14. FPGA Resources for System Design
15. Timing Closure and Pipelining
16. FSM Optimisation
17. FSM Partitioning
18. Linked FSMs
19. State Reachability Exercises
20. Practical: the rc_sample Stage
21. Illegal States, Deadlock and Safe FSMs
22. Practical: the msf_symbols Stage
23. Practical: Putting It Together
24. Testing Digital Circuits
25. Design for Testability
26. Built-In Self-Test and Boundary Scan (with the Built-In Self-Test practical)
27. Asynchronous FSMs

## Do I need an FPGA board?

No. Every practical can be completed and checked without one. The designs you write are real designs that would work
on the Basys 3 unchanged, but you only need the board for the optional parts of each practical headed *On the
hardware*.

| Without a board you can | With a Basys 3 you can also |
|---|---|
| Write every design and testbench, and check each stage of the receiver in the simulator against a genuine recording of the MSF and DCF77 signals, with added noise and a drop-out | Program the board and run your designs: the self-test on its LEDs, and the finished receiver |
| Synthesise the complete receiver for the Basys 3's FPGA, and check from Vivado's reports that it meets timing at 100 MHz, has no latches and puts every signal on the right pin | With an MSF receiver module, within range of the transmitter, decode the live time, and meet interference that the recording does not have |

Working without a board, you can still reach all four learning outcomes. Each practical in the workbook says which
parts need the board.

## What you need

* [AMD Vivado Design Suite](https://www.amd.com/en/products/software/adaptive-socs-and-fpgas/vivado.html). The free
  version is enough: it supports the Basys 3's Artix-7 FPGA (see
  [AMD's licensing options](https://www.amd.com/en/products/software/adaptive-socs-and-fpgas/vivado/vivado-licensing-options.html)).
  It is a large download, of tens of gigabytes.
* [Microsoft Visual Studio Code](https://code.visualstudio.com/download)
* [Task](https://taskfile.dev), which runs the build scripts
* Python 3 with matplotlib, for plotting the receiver's traces
* A recent Windows or Linux system supported by Vivado. Vivado does not run on macOS.
* Optionally, a [Basys 3 Artix-7 FPGA board](https://digilent.com/reference/programmable-logic/basys-3/start) and
  an MSF receiver module

### Installing Python and matplotlib

`task <stage>.view` plots a stage's trace with the `plottrace` script, which needs Python 3 and the matplotlib
library.

On Windows:

1. Open a terminal (for example the terminal in Visual Studio Code) and type `python --version`. If it prints a
   version number, Python is installed: go to step 3.
2. If it is not found, or the Microsoft Store opens, install Python from
   [python.org](https://www.python.org/downloads/windows/). In the installer, tick **Add python.exe to PATH**, then
   close and reopen your terminal and Visual Studio Code.
3. Install matplotlib:

   ```powershell
   python -m pip install matplotlib
   ```

   Use `python -m pip`, not plain `pip`: it installs matplotlib into the same Python that the Taskfile runs.

On Linux, install matplotlib with your package manager, for example `sudo apt install python3-matplotlib` on
Ubuntu or Debian.

To check it works, run `task ip_filter.view`. A window should open with a plot of the trace.

### Windows: if Vivado is blocked by Smart App Control

On Windows 11, a simulation may stop with a message such as:

```text
'...\Vivado\bin\unwrapped\win64.o\xelab.exe' was blocked by your organization's Device Guard policy.
```

This comes from **Smart App Control**, a Windows 11 security feature, even on your own computer with no
organisation involved. Vivado's programs are not digitally signed, so Smart App Control blocks any it does not
recognise. It cannot be told to allow a single program, so the only fix is to turn it off:

1. Open **Windows Security** and go to **App & browser control**, then **Smart App Control settings**.
2. Select **Off**.
3. Run the task again.

Microsoft Defender antivirus stays on when you do this. Windows may warn that Smart App Control cannot be turned
back on without reinstalling Windows; read the warning before you agree.

On a university or work computer that someone else manages, ask your IT support instead.

## Getting started

1. Click **Use this template** on GitHub to make your own copy of this repository, then clone it, for example with
   "Clone Git Repository" in Visual Studio Code.
2. Open the top folder of the repository in Visual Studio Code.
3. Set up your tools by following the "Setting up your own computer" appendix of the workbook.
4. Work through the exercises in the workbook in order.

Common commands, run from the repository folder:

| Command | What it does |
| --- | --- |
| `task --list` | List every command |
| `task uptime_counter_testbench` | Run the supplied example design, to check your tools work |
| `task ip_filter.cap` | Run a stage on its input trace and write its output trace |
| `task ip_filter.view` | Plot a stage's output trace |
| `task ip_filter_testbench` | Run a stage and open the waveform viewer |
| `task get-reference` | Fetch a known-good output trace for each stage into `reference/` |
| `task rc_sync.cap INPUT=reference/ip_filter.cap` | Run a stage on a reference trace instead of your previous stage's output |
| `task VHDL:analyze:ip_filter.vhd` | Check the syntax of one file |
| `task rc_top_level.bit` | Synthesise the complete receiver (reports are written to `log/`) |
| `task program_rc_top_level` | Program the Basys 3 board (optional: needs the board, and an MSF receiver module to decode the live signal) |
| `task VHDL:clean-all` | Remove generated files |

Each testbench adds noise to the captured signal using a random seed made from your user name, so your results are
repeatable but not identical to anyone else's.

The Taskfile hides most of the detail of the Vivado tool chain and works the same way on Windows and Linux. A
traditional `Makefile` is also provided for Linux users.

## The AI tutor (optional)

This repository includes a Socratic VHDL tutor that runs in [Claude Code](https://code.claude.com/docs/en/vs-code)
inside Visual Studio Code. It is set up to help you learn rather than do the work for you. It knows the exercises,
the coding rules and the build commands. It can look at your files and run the simulator, then asks you questions and
gives hints in stages, but it will not write your solution.

The tutor needs a paid Claude plan or a Claude Console account with API credit. None of the exercises depend on it.
The workbook explains how to set it up and use it. Like any AI, it can be wrong, so check what it tells you against
the workbook, the simulator and your own reasoning.

If you do not have a paid Claude plan, you can still get feedback on your finished code from the **Code Reviewer**
agent for [GitHub Copilot](https://code.visualstudio.com/docs/copilot/overview), which works with the free Copilot
plan. Once your testbench passes, it checks your design and testbench against the course coding rules and explains
what could be improved, without rewriting your code. The workbook explains how to use it.

## Saving your work

Commit and push your work to GitHub regularly, at least at the end of every work session and each time you finish an
exercise. In Visual Studio Code:

* Go to the "Source Control" panel.
* Select the changed files you want to push (I suggest selecting all) and choose "Commit and Sync".

Put your name at the top of each file you write, and note any help you had, from people or from AI tools.

## Getting course updates

The course is updated from time to time, for example with a corrected testbench or a new edition of the workbook.
Your copy does not change by itself, but you can pull each update into it. First commit your own work, then open a
terminal in your repository folder (**Terminal > New Terminal** in Visual Studio Code) and run:

```sh
git remote add course https://github.com/willijar/FurtherVHDL.git   # the first time only
git pull --no-rebase course main
```

The **first** time, add `--allow-unrelated-histories` to the `git pull` command. Your copy was made with **Use this
template**, so until then it shares no history with the course repository.

To see whether there are updates that you have not pulled yet, run `task check-updates`. If you use the AI tutor, it
checks for you at the start of each session.

If git reports a *conflict*, a file was changed both by you and by the update. The Source Control panel in Visual
Studio Code lists these files and lets you choose, for each one, which version to keep:

* the designs you wrote: keep your version (`git checkout --ours <file>`);
* testbenches, data files, scripts and the workbook: take the course version (`git checkout --theirs <file>`);
* `Taskfile.yml`: keep both changes, so that your own entries in the `DEPENDS` map stay.

Then commit the merge. The first update is the one most likely to conflict, because git has no history to compare
against; later ones usually merge without any help. The AI tutor can talk you through it.

## Use of AI in writing this course

This course was designed and written by Dr John A.R. Williams. Claude, an AI assistant made by Anthropic, was used to
help improve the text, check technical accuracy and test the practical work. All content has been reviewed by the
author, who remains responsible for it.

## Licence

Copyright &copy; 2026 Dr John A.R. Williams.

The code in this repository is free software: you can redistribute it and/or modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your
option) any later version. It is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without
even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See [LICENSE](LICENSE) for the full
text of the GNU General Public License.

The workbook is licensed under the
[Creative Commons Attribution-ShareAlike 4.0 International License](https://creativecommons.org/licenses/by-sa/4.0/).

`Basys3_Master.xdc`, the Basys 3 master constraints file, is Copyright &copy; 2017 Digilent, from
[Digilent's XDC repository](https://github.com/Digilent/digilent-xdc), and is used under the MIT License: see
[LICENSES/MIT.txt](LICENSES/MIT.txt). The constraints files you make from it keep its pin lines under that
licence.
