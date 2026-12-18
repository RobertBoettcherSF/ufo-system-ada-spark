package body Ufo_Kern.Stroke_Font with SPARK_Mode is

   Empty_Seg : constant Segment := (0, 0, 0, 0);

   function Glyph_Of (C : Character) return Glyph is
      pragma Unreferenced (C);
   begin
      return (Count => 0, Segs => [others => Empty_Seg]);
   end Glyph_Of;

end Ufo_Kern.Stroke_Font;
