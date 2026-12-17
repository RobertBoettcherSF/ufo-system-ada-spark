# ufo-system-ada-spark

A small Ada (SPARK-ready) model of a craft that holds its position against strong wind, spins about its own axis without changing its path, and switches between hover, atmospheric cruise and interstellar travel. It is inspired by publicly described flight observations of unidentified aerial phenomena.

Direction: this repository is being turned into a first-person flight simulation that runs in the browser (plain Ada compiled to WebAssembly, desktop and phone). The plan is in docs/PLAN-flight-sim.md. What exists today is the terminal model described below.

## Layout

- src/ufo_system.ads and src/ufo_system.adb: the core package (state record, contracts).
- app/main.adb: terminal application (interactive mode and a scripted demo).
- tests/: the test framework, the test cases and two helpers (a probe for the runner's exit status and a scripted terminal check).
- run-tests.sh: builds everything and runs every check.
- tools/check_docs.sh: checks the documentation and the licence.
- tools/gates.sh and tools/gates.list: the same checks as resumable gates for both compilers.
- docs/: plan, glossary, references, audit notes.

## Build and test

You need GNAT 12 or newer (gnatmake). The reference compiler is GNAT 12.3.

    ./run-tests.sh

The script builds the tests and the terminal application with contracts on and every warning treated as an error, links the Ada runtime statically, runs the tests, runs the demo, runs scripted terminal sessions and checks the documentation. It prints one summary line per step and ends with "smoke ok". The exit status is the verdict.

To use another compiler: GNATMAKE=/path/to/gnatmake ./run-tests.sh

## Run the terminal application

    ./obj/native/main          # interactive mode, type help
    ./obj/native/main demo     # scripted demonstration
    ./obj/native/main help     # usage

Interactive commands (type help for the exact list): state, rotate, wind <knots>, mode <hover|interstellar|cruise>, speed, altitude, heading, temp, env, obstacle, calculate_target, adjust, regulate_temp, emergency_cool, damage, repair, quit.

## Behaviour notes

- wind <knots> needs a hull above 50 percent and an atmosphere; in vacuum only a wind of 0 is accepted.
- One regulate_temp is one control step: 1 C towards the comfort range (18 to 25 C). Above 30 C the emergency cooling removes 5 C.
- The values in this model are placeholders from the first version of the repository and are being checked one by one; see docs/AUDIT-legacy.md.

## SPARK

The core package carries SPARK_Mode and contracts. A proof run is optional and not part of the checks yet:

    gnatprove -P src/ufo_system.gpr

## Licence

MIT, see LICENSE.
