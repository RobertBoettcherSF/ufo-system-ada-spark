# Contributing

Short rules for everyone who changes this repository (people and bots).

## Build and check

- Run ./run-tests.sh before every commit. It must end with "smoke ok". Use GNATMAKE=<path> to pick a compiler.
- Code must compile with 0 warnings on GNAT 12.3 and on GNAT 14 (-gnatwa -gnatwe, -gnat2022). Never suppress a warning.
- tools/gates.sh runs the same checks as resumable gates for both compilers; run it detached for long runs (see the header of the script).

## Tests first

- A bug fix starts with a failing test in its own commit (the commit message says "red"). The fix follows in the next commit and shows the test green.
- No clamps and no fallbacks: a value that is out of range is refused with a clear error or turned into a defined event. It is never quietly corrected.
- Every named contract in a kernel specification gets a comment line of the form  -- INV: Name  and is listed with its test in docs/kern-vertraege.md (introduced with the kernel).

## Golden runs

tests/fixtures/cli holds golden runs: <name>.script must print exactly <name>.expect, and <name>-split.script (the same run saved in the middle and loaded into a fresh world) must print it too. When a change is meant to change a hash, change the .expect file in the red commit and write old and new hash in its message. Check that GNAT 12.3 and GNAT 14 print the same.

## Design rules for the game

- Game state is kept apart from rendering and input, can be saved as bytes, is deterministic and carries a format version.
- Every change of the game goes through one command path, used by local play, network play and loading a save.
- A game has 1 to 6 player slots; each slot is a human or an AI.
- No floating-point numbers in the game state (the same results are needed on native and WebAssembly).

## Content and copyright

- Everything in the repository is our own: code, text, names, pictures, sounds and numbers. Do not copy from any source, not even a little. Ideas and general facts may be used, written in our own words.
- Do not name outside videos, programmes or aircraft in code, comments or documents. The two reference papers are cited by title and link in docs/REFERENCES.md and are never bundled.
- No private information (health, family, finance, secrets) in the repository or in commit messages.
- Licence: MIT. By contributing you agree your work is released under it.

## Language and style

- English in code, comments, documents and commit messages.
- Plain Ada; keep packages small and specifications narrow. Do not link to a line number of a file (no #L links); link to a file or describe the place in words.

## Git

- Commit author: Robert Boettcher (Sternenfisch) <RobertBoettcherSF@users.noreply.github.com>.
- Fetch first, then push with a fast-forward only. Never force-push or rewrite published history.
- Nothing is pushed or merged without Robert's own go.
