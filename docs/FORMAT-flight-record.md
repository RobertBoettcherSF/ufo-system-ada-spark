# Flight record format (version 1)

A flight record is the export file of one flight test: the telemetry the
kernel recorded, exactly as integers, plus everything needed to read and
check it. It is a sister format to the neuralese step format: small,
self-describing, versioned and checked by a CRC. File extension: .uftr.
The kernel builds and checks the bytes (Ufo_Kern.Flight_Record); hosts only
write and read files (ufo_cli: export <slot> <file>).

All numbers are little-endian. Signed values are two's complement.

## Header (80 bytes)

| Offset | Size | Field | Meaning |
| --- | --- | --- | --- |
| 0 | 4 | magic | the ASCII letters UFTR |
| 4 | 2 | version | 1 |
| 6 | 2 | flags | 0 (any other value is refused) |
| 8 | 8 | world seed | seed of the run |
| 16 | 8 | test seed | seed of this flight test (programme generator) |
| 24 | 2 | world format | save format version of the kernel that wrote it (2) |
| 26 | 2 | slot | 1 .. 6 |
| 28 | 2 | sample interval | ticks between samples (16) |
| 30 | 2 | ticks per second | 64 |
| 32 | 8 | first tick | world tick at which the test started |
| 40 | 8 | last tick | last world tick observed while the test ran |
| 48 | 8 | stop hash | world hash (FNV-1a over the save bytes) at export |
| 56 | 8 | over low | ticks with felt load above 3 g |
| 64 | 8 | over high | ticks with felt load above 9 g |
| 72 | 2 | channel count | 31 |
| 74 | 2 | reserved | 0 |
| 76 | 4 | sample count | 0 .. 1024 |

## Channel table (31 entries of 20 bytes)

Each entry: the channel name in ASCII, padded with zero bytes to 16 bytes;
a unit code (2 bytes); a scale exponent (2 bytes, signed): the decimal SI
prefix of the unit (-6 for micrometres, else 0).

| Unit code | Unit | To SI |
| --- | --- | --- |
| 0 | tick | 1/64 s |
| 1 | micrometre | 1e-6 m |
| 2 | micrometre per tick | 64e-6 m/s |
| 3 | micrometre per tick squared (velocity change of one tick) | 4096e-6 m/s^2 |
| 4 | micrometre per second squared | 1e-6 m/s^2 |
| 5 | Q30 (2^30 = 1.0) | divide by 2^30 |
| 6 | Q30 radian per tick | 64 / 2^30 rad/s |
| 7 | enumeration position | see below |

Channels in order: TICK, POS_X, POS_Y, POS_Z, VEL_X, VEL_Y, VEL_Z,
HULL_ACC_X, HULL_ACC_Y, HULL_ACC_Z (world frame), FELT_X, FELT_Y, FELT_Z
(felt load at the standing person's middle, craft frame), FELT_PEAK (largest
felt-load length on any tick since the previous sample), FELT_EDGE (largest
felt-load length on the deck edge), HEAD_FEET (length of the head-minus-feet
difference), FELT_FIELD (reserved for the field model of M6, always 0),
ATT_W, ATT_X, ATT_Y, ATT_Z (attitude quaternion), RATE_X, RATE_Y, RATE_Z,
GROUND_SPEED, AIRSPEED (length of velocity minus wind), ALTITUDE (lowest
point of the enclosing sphere above the local sea), MODE (0 Manual, 1 Auto,
2 Flight_Test), PHASE (0 Idle, 1 Cruise, 2 Approach, 3 Arrived, 4 Landing,
5 Landed), MAN_KIND (0 None, 1 Hover_Dart, 2 Point_And_Climb,
3 Drop_And_Climb, 4 Sharp_Turn, 5 J_Hook, 6 Retrograde_Orbit, 7 Rocking,
8 Axial_Spin, 9 Sprint, 10 Speed_Match), MAN_STEP (ticks).

## Samples

sample count times 31 signed 64-bit values, sample after sample, channels
in table order, exactly as the kernel produced them.

## CRC

A CRC-32 (the common reflected polynomial 0xEDB88320, start value all ones,
result inverted) over every byte before it, 4 bytes.

## Checks when reading

The size must be 80 + 620 + 248 * sample count + 4 bytes. The reader
refuses, in this order: a short or mismatched size (Bad_Size), another
magic (Bad_Magic), another version (Bad_Version), a CRC mismatch (Bad_Crc),
and any header or table value that differs from this document (Bad_Value).
Nothing is converted or guessed.
