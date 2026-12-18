package body Ufo_Kern.Music with SPARK_Mode is

   function Beat_Freq_Hz (Seed : U64; Beat : U64) return Natural is
      pragma Unreferenced (Seed, Beat);
   begin
      return 0;
   end Beat_Freq_Hz;

end Ufo_Kern.Music;
