# ufo-system-ada-spark

![Side-view cutaway: a dark cube with two standing crew figures inside a clear sphere, hovering above the sea](docs/img/readme-hero.svg)

*The default craft at true scale: a 2.5 m cube whose corners touch a clear sphere of about 2.165 m radius; the two 1.87 m figures show the size.*

A first-person flight simulation of a craft that moves without wings or lift: it holds its path against a strong headwind, turns about any axis without changing its path, and later travels through a reshaped vacuum. The goal is a browser game (plain Ada compiled to WebAssembly) for desktop and phone. The plan is in docs/PLAN-flight-sim.md.

What exists today (milestone M4) is the deterministic simulation kernel with the flight model (smooth motion, sea, Auto with landing, flight tests, crew load, formation), a flight-test recorder with its export format, a script runner, an integer-only host ABI compiled to WebAssembly (40 KB), and a minimal single-file verification page (web/index.html) that checks WASM hashes against native. The 3D scene and cockpit come in M5.

## Layout

- base/: integer helpers, FNV-1a hash, random generator, byte codec.
- kern/: the simulation kernel. World state (tick, seed, six slots), crafts, the one command path, computer pilots, the tick step and the save format. Integers only, so every compiler gives the same bits.
- host/: integer-only host ABI (Ufo_Host) and WASM runtime adapters (last-chance handler, static secondary stack). No game logic.
- app/ufo_cli.adb: script runner. It replays commands, prints state hashes and craft state, and exports flight records (docs/FORMAT-flight-record.md).
- web/: single-file HTML verification page with inlined base64 WASM (web/index.html), sibling stamp (web/version.txt), and source template (web/template.html).
- tests/: kernel tests, host ABI smoke test, the test framework, script fixtures, WASM CLI runner, and the error-path check of the runner.
- tools/: contract checker (inv_check), documentation check, WASM and web build scripts, native-vs-WASM hash check, gate runner, and the generator of the README picture (readme_hero.adb; run-tests.sh checks that it reproduces docs/img/readme-hero.svg byte for byte).
- docs/: plan, contract table (kern-vertraege.md), glossary, references, audit notes on the first version.

## Build and test

You need GNAT 12 or newer (gnatmake). The reference compiler is GNAT 12.3.

    ./run-tests.sh

The script builds everything with contracts on. Every warning counts as an error, and the Ada runtime is linked statically. It then:

- runs the 51 kernel tests and the native host ABI smoke test;
- checks the 41 contracts against docs/kern-vertraege.md and the tests;
- replays the script fixtures against golden hashes, including a save and load in the middle of a run;
- checks the error messages of the runner, the README picture, and the documentation.

It prints one line per step and ends with "smoke ok". The exit status is the verdict.

To use another compiler: GNATMAKE=/path/to/gnatmake ./run-tests.sh

## WebAssembly build and check

Requires the shared AdaWebPack toolchain (ADAWEBPACK, default ~/toolchains/adawebpack-24), wasm-ld (WASM_LD, default /workspace/bin/wasm-ld), and Node.js:

    sh tools/check_wasm.sh
    sh tools/build_web.sh

To run all gates (GNAT 12.3, GNAT 14, docs, contracts, WASM):

    sh tools/gates.sh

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
