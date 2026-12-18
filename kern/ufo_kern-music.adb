package body Ufo_Kern.Music with SPARK_Mode is

   function Mix (V : U64) return U64 is
      X : U64 := V;
   begin
      X := (X xor (X / 2**30)) * 16#BF58_476D_1CE4_E5B9#;
      X := (X xor (X / 2**27)) * 16#94D0_49BB_1331_11EB#;
      return X xor (X / 2**31);
   end Mix;

   function Beat_Freq_Hz (Seed : U64; Beat : U64) return Natural is
      Bar  : constant U64 := Beat / 4;
      Step : constant U64 := Beat mod 4;
      Root : constant U64 := Mix (Seed xor (Bar * 16#9E37_79B9_7F4A_7C15#)) mod U64 (Scale_Length);
      Off  : constant U64 :=
        (if Step = 0 then 0
         else Mix (Seed xor ((Beat + 1) * 16#517C_C1B7_2722_0A95#)) mod 5);
      Idx  : constant Scale_Index := Scale_Index ((Root + Off) mod U64 (Scale_Length));
   begin
      return Scale (Idx);
   end Beat_Freq_Hz;

end Ufo_Kern.Music;
