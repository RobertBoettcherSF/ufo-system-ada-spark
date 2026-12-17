# Kernel contracts (kern-vertraege)

Every contract is a comment `-- INV: <Name>` in a specification under `kern/`,
one row in this table and one test procedure `Test_Inv_<Name>` under `tests/`.
`tools/inv_check` checks all three directions on every run of `./run-tests.sh`
and in the `inv` gate: no contract without row and test, no row or test without contract.

Where a contract can be stated as a Pre or Post condition, the specification
carries it too; the plain-Ada build checks those at run time (`-gnata`).

| INV | Package | Meaning | Test |
| --- | --- | --- | --- |
| Roundtrip_Identity | Ufo_Kern.Save | Decoding the bytes of Encode (W) gives Ok and exactly W; the hash survives the round trip. | Test_Inv_Roundtrip_Identity |
| Format_Version_Checked | Ufo_Kern.Save | Another magic or format version is refused (Bad_Magic, Bad_Version); nothing is converted or guessed. | Test_Inv_Format_Version_Checked |
| Bounds_Hold | Ufo_Kern.Save | Every decoded value is range-checked and the first bad index is reported; a world without occupied slot is refused; Step keeps every value in range. | Test_Inv_Bounds_Hold |
| Attitude_Unit_Length | Ufo_Kern.Attitude | Integrating any rates keeps the quaternion within 2**34 of unit length (|q|**2 = 2**60) for any number of ticks; tested over one million ticks. | Test_Inv_Attitude_Unit_Length |
