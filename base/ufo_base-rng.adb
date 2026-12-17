package body Ufo_Base.Rng with SPARK_Mode is

   function Shift_Right (V : U64; N : Natural) return U64 is (V / 2**N)
     with Pre => N in 1 .. 63;

   procedure Next (State : in out U64; Value : out U64) is
      Z : U64;
   begin
      State := State + 16#9E37_79B9_7F4A_7C15#;
      Z := State;
      Z := (Z xor Shift_Right (Z, 30)) * 16#BF58_476D_1CE4_E5B9#;
      Z := (Z xor Shift_Right (Z, 27)) * 16#94D0_49BB_1331_11EB#;
      Value := Z xor Shift_Right (Z, 31);
   end Next;

end Ufo_Base.Rng;
