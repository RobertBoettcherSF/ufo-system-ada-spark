--  Deterministic procedural music sequence (120 BPM, one blip per beat).
--  Pure integer function of (Seed, Beat) with pitches from an own scale.
package Ufo_Kern.Music with SPARK_Mode, Pure is

   Scale_Length : constant := 8;
   type Scale_Index is range 0 .. Scale_Length - 1;
   type Freq_Array is array (Scale_Index) of Positive;

   --  Own calm eight-note scale in Hz (A3 to D5, integer frequencies).
   Scale : constant Freq_Array := [220, 262, 294, 330, 392, 440, 523, 587];

   -- INV: Music_Deterministic
   --  Beat_Freq_Hz is a pure integer function of (Seed, Beat) that always
   --  returns a pitch from Scale, identical on native and WASM.
   function Beat_Freq_Hz (Seed : U64; Beat : U64) return Natural;

end Ufo_Kern.Music;
