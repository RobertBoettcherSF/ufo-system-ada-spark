with Ufo_Base.Ints; use Ufo_Base.Ints;

package body Ufo_Kern.Shapes with SPARK_Mode is

   M : constant := 1_000_000;   --  one metre

   --  Interior is a box: deck on the floor, height between floor and roof.
   function Box (Kind : Hull_Shape; Enclosing, HX, HY, HZ, Zones : I64) return Geometry is
      Height : constant I64 := 2 * (HZ - Wall);
   begin
      return (Kind => Kind, Enclosing => Enclosing, Half_X => HX, Half_Y => HY, Half_Z => HZ,
              Deck_Drop => HZ - Wall, Deck => Square,
              Deck_Half => (if Height >= Stand_Height then I64'Min (HX, HY) - Wall else 0),
              Head_Room => Height, Damage_Zones => Zones);
   end Box;

   --  Interior is a sphere of radius Inner - Wall.
   function Round_Inside (Kind : Hull_Shape; Enclosing, HX, HY, HZ, Inner, Zones : I64) return Geometry is
      RI : constant I64 := Inner - Wall;
   begin
      if RI >= M then
         return (Kind => Kind, Enclosing => Enclosing, Half_X => HX, Half_Y => HY, Half_Z => HZ,
                 Deck_Drop => M, Deck => Round, Deck_Half => Isqrt (RI * RI - M * M),
                 Head_Room => RI + M, Damage_Zones => Zones);
      else
         return (Kind => Kind, Enclosing => Enclosing, Half_X => HX, Half_Y => HY, Half_Z => HZ,
                 Deck_Drop => 0, Deck => Round, Deck_Half => 0, Head_Room => 0, Damage_Zones => Zones);
      end if;
   end Round_Inside;

   function Geometry_Of (Kind : Hull_Shape; Sphere_Radius : Radius_Range) return Geometry is
     (case Kind is
         when Sphere =>
            Round_Inside (Sphere, Sphere_Radius, Sphere_Radius, Sphere_Radius, Sphere_Radius, Sphere_Radius, 1),
         when Cube_In_Sphere =>
            Box (Cube_In_Sphere, Default_Radius, Cube_Edge / 2, Cube_Edge / 2, Cube_Edge / 2, 6),
         when Capsule =>
            Round_Inside (Capsule, 6 * M, 6 * M, 2_500_000, 2_500_000, 2_500_000, 3),
         when Flat_Square =>
            Box (Flat_Square, 63_710_282, 45 * M, 45 * M, 3 * M, 4),
         when Tetrahedron =>
            Round_Inside (Tetrahedron, 4 * M, 4 * M, 4 * M, 4 * M, 1_333_333, 4),
         when Cube =>
            Box (Cube, 4 * M, 2_309_401, 2_309_401, 2_309_401, 6),
         when Octahedron =>
            Round_Inside (Octahedron, 4 * M, 4 * M, 4 * M, 4 * M, 2_309_401, 8),
         when Dodecahedron =>
            Round_Inside (Dodecahedron, 4 * M, 4 * M, 4 * M, 4 * M, 3_178_617, 12),
         when Icosahedron =>
            Round_Inside (Icosahedron, 4 * M, 4 * M, 4 * M, 4 * M, 3_178_617, 20));

end Ufo_Kern.Shapes;
