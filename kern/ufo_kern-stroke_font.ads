--  Own drawn stroke font on a 4 x 6 integer cell grid. No named font.
package Ufo_Kern.Stroke_Font with SPARK_Mode, Pure is

   Cell_W : constant := 4;
   Cell_H : constant := 6;
   Max_Glyph_Segments : constant := 8;

   type Segment is record
      X1, Y1, X2, Y2 : Integer range 0 .. 6;
   end record;

   type Segment_Array is array (1 .. Max_Glyph_Segments) of Segment;

   type Glyph is record
      Count : Natural range 0 .. Max_Glyph_Segments;
      Segs  : Segment_Array;
   end record;

   function Glyph_Of (C : Character) return Glyph;

end Ufo_Kern.Stroke_Font;
