--  Kernel and base tests. Tests named Test_Inv_<Name> belong to the contract
--  "-- INV: <Name>" in a kern specification (see docs/kern-vertraege.md).
with Kern_Check; use Kern_Check;
with Ufo_Base; use Ufo_Base;
with Ufo_Base.Ints;
with Ufo_Base.Hash;
with Ufo_Base.Rng;
with Ufo_Base.Codec;

procedure Kern_Tests is

   procedure Test_Base_Ints is
      use Ufo_Base.Ints;
   begin
      Start ("Base_Ints");
      Check (Floor_Div (7, 2) = 3, "7 / 2 rounds down to 3");
      Check (Floor_Div (-7, 2) = -4, "-7 / 2 rounds down to -4");
      Check (Floor_Div (-8, 2) = -4, "-8 / 2 is -4");
      Check (Floor_Div (-1, 64) = -1, "-1 / 64 rounds down to -1");
      Check (Isqrt (0) = 0, "isqrt 0");
      Check (Isqrt (15) = 3, "isqrt 15");
      Check (Isqrt (16) = 4, "isqrt 16");
      Check (Isqrt (2**62 - 1) = 2**31 - 1, "isqrt of the largest allowed input");
      Check (To_U64 (-1) = U64'Last, "-1 is all ones");
      Check (To_I64 (To_U64 (I64'First)) = I64'First, "round trip of the smallest value");
      Check (To_I64 (To_U64 (I64'Last)) = I64'Last, "round trip of the largest value");
   end Test_Base_Ints;

   procedure Test_Base_Hash is
      use Ufo_Base.Hash;
      Empty : constant Byte_Array (1 .. 0) := [others => 0];
      A     : constant Byte_Array := [1 => Character'Pos ('a')];
      U     : constant Byte_Array := [Character'Pos ('U'), Character'Pos ('F'), Character'Pos ('O')];
   begin
      Start ("Base_Hash");
      --  Values computed independently with the published FNV-1a 64 constants.
      Check (Of_Bytes (Empty) = 16#CBF2_9CE4_8422_2325#, "hash of no bytes");
      Check (Of_Bytes (A) = 16#AF63_DC4C_8601_EC8C#, "hash of 'a'");
      Check (Of_Bytes (U) = 16#622E_CA19_DB5E_FA77#, "hash of 'UFO'");
      Check (Hex (16#00AF_63DC_4C86_01EC#) = "00af63dc4c8601ec", "hex keeps leading zeros");
   end Test_Base_Hash;

   procedure Test_Base_Rng is
      S : U64 := 0;
      V : U64;
   begin
      Start ("Base_Rng");
      --  Values computed independently from the same algorithm description.
      Ufo_Base.Rng.Next (S, V);
      Check (V = 16#E220_A839_7B1D_CDAF#, "first value for state 0");
      Ufo_Base.Rng.Next (S, V);
      Check (V = 16#6E78_9E6A_A1B9_65F4#, "second value for state 0");
      Ufo_Base.Rng.Next (S, V);
      Check (V = 16#06C4_5D18_8009_454F#, "third value for state 0");
   end Test_Base_Rng;

   procedure Test_Base_Codec is
      use Ufo_Base.Codec;
      Buf : Byte_Array (1 .. 16) := [others => 0];
      P   : Positive := 1;
      X   : I64;
      Y   : U64;
   begin
      Start ("Base_Codec");
      Put_I64 (Buf, P, -2);
      Put_U64 (Buf, P, 16#0102_0304_0506_0708#);
      Check (P = 17, "two values take 16 bytes");
      Check (Buf (1) = 16#FE# and then Buf (8) = 16#FF#, "-2 is little-endian two's complement");
      Check (Buf (9) = 16#08# and then Buf (16) = 16#01#, "little-endian byte order");
      P := 1;
      Get_I64 (Buf, P, X);
      Get_U64 (Buf, P, Y);
      Check (X = -2 and then Y = 16#0102_0304_0506_0708#, "values read back");
   end Test_Base_Codec;

begin
   Test_Base_Ints;
   Test_Base_Hash;
   Test_Base_Rng;
   Test_Base_Codec;
   Finish;
end Kern_Tests;
