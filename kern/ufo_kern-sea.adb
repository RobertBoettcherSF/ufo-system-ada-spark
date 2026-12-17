with Ufo_Base.Trig;
with Ufo_Base.Ints;

package body Ufo_Kern.Sea with SPARK_Mode is

   type Wave is record
      Amplitude  : I64;   --  um
      Wavelength : I64;   --  um
      Omega      : I64;   --  phase advance per tick, 1/65536 turn
   end record;

   --  Long swell, medium sea, short chop. Omega follows the deep-water
   --  rule (period about sqrt (2 pi wavelength / g)), rounded.
   Waves : constant array (1 .. 3) of Wave :=
     [(Amplitude => 600_000, Wavelength => 60_000_000, Omega => 165),
      (Amplitude => 300_000, Wavelength => 25_000_000, Omega => 256),
      (Amplitude => 120_000, Wavelength =>  8_000_000, Omega => 453)];

   function Height (Seed : U64; X, Y : Coord; Tick : Tick_Count) return I64 is
      Sum : I64 := 0;
   begin
      for I in Waves'Range loop
         declare
            Wv    : Wave renames Waves (I);
            Bits  : constant U64 := Seed / 2**(16 * (I - 1));
            Dir   : constant I64 := Ufo_Base.Ints.To_I64 (Bits mod 65_536);
            Start : constant I64 := Ufo_Base.Ints.To_I64 ((Seed / 2**48 + U64 (I) * 21_845) mod 65_536);
            Dx    : constant I64 := Ufo_Base.Trig.Cos (Dir) / 2**22;   --  Q8
            Dy    : constant I64 := Ufo_Base.Trig.Sin (Dir) / 2**22;
            Along : constant I64 := Ufo_Base.Ints.Floor_Div (Dx * X + Dy * Y, 256);
            Space : constant I64 :=
              Ufo_Base.Ints.Floor_Div ((Along mod Wv.Wavelength) * 65_536, Wv.Wavelength);
            Phase : constant I64 := (Space + (Tick mod 65_536) * Wv.Omega + Start) mod 65_536;
         begin
            Sum := Sum + Ufo_Base.Ints.Floor_Div (Wv.Amplitude * Ufo_Base.Trig.Sin (Phase), 2**30);
         end;
      end loop;
      return Sum;
   end Height;

end Ufo_Kern.Sea;
