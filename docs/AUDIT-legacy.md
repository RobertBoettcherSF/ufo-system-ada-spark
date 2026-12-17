# Audit of the first version of this repository

The first version (package Ufo_System, terminal application, tests) was written quickly and was never run end to end. Every formula, constant, comment, test and README statement is treated as unverified until a test or a written derivation backs it. This file lists what the M1 audit (2026-12-17) found. Legacy code may be replaced freely; the kernel of the flight simulation (docs/PLAN-flight-sim.md) will not reuse these rules unless they are re-derived.

## Fixed in M1 (each with a red test committed first)

1. GNAT 12 warning: a precondition that is always true on an unsigned range (Adjust_To_Environment).
2. The test runner exited with status 0 even when tests failed.
3. Compensate_Wind: the postcondition could fail in vacuum because the body silently reset the wind to 0. Now a non-zero request in vacuum is refused by the precondition.
4. Regulate_Temperature snapped the temperature to a comfort limit (a clamp). Now one call is one 1 C control step. Emergency_Cooling carried a lower bound that could never apply (above 30 C the result is always above 25 C); it now removes exactly 5 C.
5. Terminal application: the helper that splits a command line used a non-short-circuit test and crashed with an index error on the last word of every line. That made every command with an argument fail with a misleading "invalid value" message, and even quit crashed. Fixed.
6. Terminal application: a refused wind request always blamed the hull, whatever the real reason. It now names the hull or the missing atmosphere.
7. README: named 12 test cases (the suite has 29), described a proof command that does not exist, and said the core was "SPARK-verified" although no proof had ever been run. The Makefile and the two root and test project files did not build (a library project without a library directory) and were removed; src/ufo_system.gpr now works with gnatprove.
8. LICENSE was Apache 2.0 while the README said MIT.
9. Public wording named a video and an aircraft type in comments and in the README; replaced by neutral wording.

## Found and left for later milestones

Numbers and physics claims (all unverified or wrong):
- Max_Achievable_Speed_Const is 299_493_155 and is described as 99.9 percent of the speed of light. 99.9 percent of 299_792_458 is 299_492_665 (rounded down). The constant is wrong by 490 m/s.
- Moon_Escape_Velocity is 2_375 m/s; commonly quoted values round to about 2_380 m/s. The Earth value 11_186 and the Mars value 5_027 are plausible. All three need a derivation (own computation from mass and radius) before they stay.
- The speed targets are invented: hover 10 m/s "for stability", atmospheric cruise target equal to escape velocity "so the craft can escape instantly", obstacle evasion speeds 10 km/s, 1 km/s and 100 m/s at the thresholds 1000 km and 100 km.
- Interstellar mode inside an atmosphere forces a speed of at least the escape velocity (11 km/s near the ground) while capping altitude at 15 km. That is not a flyable state; heating alone would destroy a real vehicle.
- Hover limits (50 m/s, called "about 100 knots": it is about 97 knots; altitude at most 1 km), altitude caps by pressure (5, 12 and 15 km at 500 and 100 hPa), a minimum deep-space altitude of 16 000 km and a minimum deep-space speed of 10 km/s are invented values.
- The rule that wind compensation needs more than 50 percent hull is a game rule without a source.
- A wind up to 5000 knots is accepted (about Mach 7.5 at sea level); the range is arbitrary.
- The comment "later this would call the anti-gravity API" describes nothing that exists. Is_Rotating is a Boolean: there is no rotation angle, rate or axis, and no relation between rotation and the flight path. The model has no motion at all: speed, altitude and heading are values set by commands.
- Current_Altitude and Environment.Relative_Distance both exist and nothing relates them.

Structure:
- Adjust_To_Environment is a pile of Min and Max clamps. That conflicts with the no-clamp rule and is to be replaced by interlocks that refuse a command with a reason (plan section 1.2).
- Set_Environment silently sets the wind to 0 in vacuum, and Adjust_To_Environment ends with a "sanity check" that does the same. Both hide invalid states instead of rejecting them.
- Atmospheric_Pressure is a Float. Floats are not allowed in the deterministic kernel (plan section 1.1); pressure will be an integer in pascals.
- Degrees is 0 .. 359 without a wrap rule.
- Core_Temperature mixes the temperature of the core and the cabin comfort range.

Tests:
- Tests 20 to 25 encode the invented speed and altitude rules above, so they pass by construction.
- Several tests end with an assertion that is always true (Assert (True, ...)) inside an exception handler; they inflate the pass count. Tests that expect a precondition failure accept any assertion error, so they cannot tell a precondition from a postcondition (the new vacuum test checks the message).
- The framework stores test names in a 100 character buffer without a length check, and allows at most 100 tests.

Terminal application:
- Reading a line at the end of the input without a quit command raises an end-of-file error instead of leaving.
- Many handlers catch every exception and print a generic message, which hid defect 5 above.
- The argument test prints a hint that points to a command that does not exist.

## Removal (M2)

The first version (package Ufo_System, its terminal application and its tests) was removed at the end of M2, when the new kernel and the script runner covered the smoke run. None of its formulas, constants or rules were carried over. The notes above stay as a record of what was found.
