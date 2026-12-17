--  Pseudo-random generator: a 64-bit counter advanced by a fixed odd step and
--  mixed by two multiply-xorshift rounds. The whole state is one U64, kept in
--  the World, so a run is reproduced by its seed.
package Ufo_Base.Rng with SPARK_Mode, Pure is
   procedure Next (State : in out U64; Value : out U64);
end Ufo_Base.Rng;
