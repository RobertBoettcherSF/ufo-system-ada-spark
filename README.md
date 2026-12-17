# ufo-system-ada-spark

A first-person flight simulation of a craft that moves without wings or lift: it holds its path against a strong headwind, turns about any axis without changing its path, and later travels through a reshaped vacuum. The goal is a browser game (plain Ada compiled to WebAssembly) for desktop and phone. The plan is in docs/PLAN-flight-sim.md.

What exists today (milestone M3) is the headless simulation kernel with the flight model (smooth motion, sea, Auto with landing, flight tests, crew load, formation), a flight-test recorder with its export format, and a script runner. There is no picture yet.

## Layout

- base/: integer helpers, FNV-1a hash, random generator, byte codec.
- kern/: the simulation kernel. World state (tick, seed, six slots), crafts, the one command path, computer pilots, the tick step and the save format. Integers only, so every compiler gives the same bits.
- app/ufo_cli.adb: script runner. It replays commands, prints state hashes and craft state, and exports flight records (docs/FORMAT-flight-record.md).
- tests/: kernel tests, the test framework, script fixtures and the error-path check of the runner.
- tools/: contract checker (inv_check), documentation check, gate runner.
- docs/: plan, contract table (kern-vertraege.md), glossary, references, audit notes on the first version.

## Build and test

You need GNAT 12 or newer (gnatmake). The reference compiler is GNAT 12.3.

    ./run-tests.sh

The script builds everything with contracts on. Every warning counts as an error, and the Ada runtime is linked statically. It then:

- runs the 49 kernel tests;
- checks the 39 contracts against docs/kern-vertraege.md and the tests;
- replays the script fixtures against golden hashes, including a save and load in the middle of a run;
- checks the error messages of the runner and the documentation.

It prints one line per step and ends with "smoke ok". The exit status is the verdict.

To use another compiler: GNATMAKE=/path/to/gnatmake ./run-tests.sh

## Script runner

    ./obj/native/ufo_cli tests/fixtures/cli/flight.script
    ./obj/native/ufo_cli tests/fixtures/cli/autoland.script
    ./obj/native/ufo_cli tests/fixtures/cli/flighttest.script
    ./obj/native/ufo_cli tests/fixtures/cli/formation.script

The script format is described at the top of app/ufo_cli.adb (new, cmd, run, hash, craft, record, export, save, load).

## SPARK

The kernel specifications carry SPARK_Mode and contracts. A proof run is optional and not part of the checks yet:

    gnatprove -P ufo_kern.gpr

## Licence

MIT, see LICENSE.
