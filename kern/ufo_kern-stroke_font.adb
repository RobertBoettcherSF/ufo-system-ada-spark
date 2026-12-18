package body Ufo_Kern.Stroke_Font with SPARK_Mode is

   Z : constant Segment := (0, 0, 0, 0);

   function G0 return Glyph is
     ((Count => 0, Segs => [others => Z]));

   function G1 (A : Segment) return Glyph is
     ((Count => 1, Segs => [1 => A, others => Z]));

   function G2 (A, B : Segment) return Glyph is
     ((Count => 2, Segs => [1 => A, 2 => B, others => Z]));

   function G3 (A, B, C : Segment) return Glyph is
     ((Count => 3, Segs => [1 => A, 2 => B, 3 => C, others => Z]));

   function G4 (A, B, C, D : Segment) return Glyph is
     ((Count => 4, Segs => [1 => A, 2 => B, 3 => C, 4 => D, others => Z]));

   function G5 (A, B, C, D, E : Segment) return Glyph is
     ((Count => 5, Segs => [1 => A, 2 => B, 3 => C, 4 => D, 5 => E, others => Z]));

   function G6 (A, B, C, D, E, F : Segment) return Glyph is
     ((Count => 6, Segs => [1 => A, 2 => B, 3 => C, 4 => D, 5 => E, 6 => F, others => Z]));

   function Upper (C : Character) return Character is
     (if C in 'a' .. 'z'
      then Character'Val (Character'Pos (C) - Character'Pos ('a') + Character'Pos ('A'))
      else C);

   function Glyph_Of (C : Character) return Glyph is
   begin
      case Upper (C) is
         when '0' => return G5 ((0, 0, 4, 0), (4, 0, 4, 6), (4, 6, 0, 6), (0, 6, 0, 0), (0, 5, 4, 1));
         when '1' => return G3 ((1, 1, 2, 0), (2, 0, 2, 6), (1, 6, 3, 6));
         when '2' => return G5 ((0, 0, 4, 0), (4, 0, 4, 3), (4, 3, 0, 3), (0, 3, 0, 6), (0, 6, 4, 6));
         when '3' => return G4 ((0, 0, 4, 0), (4, 0, 4, 6), (4, 6, 0, 6), (1, 3, 4, 3));
         when '4' => return G3 ((0, 0, 0, 3), (0, 3, 4, 3), (4, 0, 4, 6));
         when '5' => return G5 ((4, 0, 0, 0), (0, 0, 0, 3), (0, 3, 4, 3), (4, 3, 4, 6), (4, 6, 0, 6));
         when '6' => return G5 ((4, 0, 0, 0), (0, 0, 0, 6), (0, 6, 4, 6), (4, 6, 4, 3), (4, 3, 0, 3));
         when '7' => return G2 ((0, 0, 4, 0), (4, 0, 1, 6));
         when '8' => return G5 ((0, 0, 4, 0), (4, 0, 4, 6), (4, 6, 0, 6), (0, 6, 0, 0), (0, 3, 4, 3));
         when '9' => return G5 ((4, 3, 0, 3), (0, 3, 0, 0), (0, 0, 4, 0), (4, 0, 4, 6), (4, 6, 0, 6));
         when 'A' => return G5 ((0, 6, 0, 1), (0, 1, 2, 0), (2, 0, 4, 1), (4, 1, 4, 6), (0, 4, 4, 4));
         when 'B' => return G6 ((0, 0, 0, 6), (0, 0, 3, 0), (3, 0, 4, 1), (4, 1, 3, 3), (0, 3, 4, 4), (4, 4, 0, 6));
         when 'C' => return G3 ((4, 0, 0, 0), (0, 0, 0, 6), (0, 6, 4, 6));
         when 'D' => return G5 ((0, 0, 0, 6), (0, 0, 3, 0), (3, 0, 4, 2), (4, 2, 3, 6), (3, 6, 0, 6));
         when 'E' => return G4 ((4, 0, 0, 0), (0, 0, 0, 6), (0, 6, 4, 6), (0, 3, 3, 3));
         when 'F' => return G3 ((4, 0, 0, 0), (0, 0, 0, 6), (0, 3, 3, 3));
         when 'G' => return G5 ((4, 0, 0, 0), (0, 0, 0, 6), (0, 6, 4, 6), (4, 6, 4, 3), (4, 3, 2, 3));
         when 'H' => return G3 ((0, 0, 0, 6), (4, 0, 4, 6), (0, 3, 4, 3));
         when 'I' => return G3 ((1, 0, 3, 0), (2, 0, 2, 6), (1, 6, 3, 6));
         when 'J' => return G4 ((1, 0, 4, 0), (3, 0, 3, 5), (3, 5, 2, 6), (2, 6, 0, 5));
         when 'K' => return G3 ((0, 0, 0, 6), (4, 0, 0, 3), (0, 3, 4, 6));
         when 'L' => return G2 ((0, 0, 0, 6), (0, 6, 4, 6));
         when 'M' => return G4 ((0, 6, 0, 0), (0, 0, 2, 3), (2, 3, 4, 0), (4, 0, 4, 6));
         when 'N' => return G3 ((0, 6, 0, 0), (0, 0, 4, 6), (4, 6, 4, 0));
         when 'O' => return G4 ((0, 0, 4, 0), (4, 0, 4, 6), (4, 6, 0, 6), (0, 6, 0, 0));
         when 'P' => return G4 ((0, 6, 0, 0), (0, 0, 4, 0), (4, 0, 4, 3), (4, 3, 0, 3));
         when 'Q' => return G5 ((0, 0, 4, 0), (4, 0, 4, 5), (4, 5, 0, 6), (0, 6, 0, 0), (2, 4, 4, 6));
         when 'R' => return G5 ((0, 6, 0, 0), (0, 0, 4, 0), (4, 0, 4, 3), (4, 3, 0, 3), (2, 3, 4, 6));
         when 'S' => return G5 ((4, 0, 0, 0), (0, 0, 0, 3), (0, 3, 4, 3), (4, 3, 4, 6), (4, 6, 0, 6));
         when 'T' => return G2 ((0, 0, 4, 0), (2, 0, 2, 6));
         when 'U' => return G3 ((0, 0, 0, 6), (0, 6, 4, 6), (4, 6, 4, 0));
         when 'V' => return G2 ((0, 0, 2, 6), (2, 6, 4, 0));
         when 'W' => return G4 ((0, 0, 0, 6), (0, 6, 2, 4), (2, 4, 4, 6), (4, 6, 4, 0));
         when 'X' => return G2 ((0, 0, 4, 6), (4, 0, 0, 6));
         when 'Y' => return G3 ((0, 0, 2, 3), (4, 0, 2, 3), (2, 3, 2, 6));
         when 'Z' => return G3 ((0, 0, 4, 0), (4, 0, 0, 6), (0, 6, 4, 6));
         when '-' => return G1 ((0, 3, 4, 3));
         when '+' => return G2 ((0, 3, 4, 3), (2, 1, 2, 5));
         when '.' => return G1 ((2, 5, 2, 6));
         when '/' => return G1 ((0, 6, 4, 0));
         when ':' => return G2 ((2, 1, 2, 2), (2, 4, 2, 5));
         when '%' => return G3 ((0, 6, 4, 0), (0, 1, 1, 1), (3, 5, 4, 5));
         when others => return G0;
      end case;
   end Glyph_Of;

end Ufo_Kern.Stroke_Font;
