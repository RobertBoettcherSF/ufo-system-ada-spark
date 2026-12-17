--  Hull geometry as data: a shape kind and its dimensions. Contact uses
--  only the enclosing sphere; the rest feeds the crew load now and the
--  pictures later (M5). All sizes in um.
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;

package Ufo_Kern.Shapes with SPARK_Mode, Pure is

   Wall          : constant := 100_000;     --  hull wall, 0.1 m (game choice)
   Person_Height : constant := 1_870_000;   --  standing crew member
   Head_Margin   : constant := 130_000;     --  free space above the head
   Stand_Height  : constant := Person_Height + Head_Margin;   --  2.0 m

   --  Default hull (Robert, 2026-12-17): a cube of 2.5 m outer edge inside a
   --  clear sphere whose inner surface the cube corners touch. The corner
   --  distance is half the space diagonal, 1.25 m * sqrt (3) =
   --  2_165_063.509 um; the stored radius is that value rounded up, so the
   --  sphere encloses the corners: (R - 1)**2 < 3 * 1_250_000**2 <= R**2.
   Cube_Edge     : constant := 2_500_000;
   Default_Radius : constant := 2_165_064;
   Default_Shape  : constant Hull_Shape := Cube_In_Sphere;

   type Deck_Kind is (Round, Square);

   type Geometry is record
      Kind         : Hull_Shape;
      Enclosing    : I64;   --  radius of the enclosing sphere (contact)
      Half_X       : I64;   --  half extents of the hull in the craft frame
      Half_Y       : I64;
      Half_Z       : I64;
      Deck_Drop    : I64;   --  deck below the centre
      Deck         : Deck_Kind;
      Deck_Half    : I64;   --  usable deck: radius (Round) or half width (Square); 0: no standing room
      Head_Room    : I64;   --  interior height above the deck at its centre
      Damage_Zones : I64;
   end record;

   function Geometry_Of (Kind : Hull_Shape; Sphere_Radius : Radius_Range) return Geometry;
   --  Sphere_Radius is used for Sphere only (a large orb is a large sphere);
   --  every other kind has fixed dimensions:
   --    Cube_In_Sphere  cube 2.5 m in a sphere of radius Default_Radius
   --    Capsule         12 m long, radius 2.5 m (enclosing 6 m)
   --    Flat_Square     90 m across, 6 m thick (enclosing half diagonal)
   --    Platonic solids circumradius 4 m; interior taken as the inscribed
   --                    sphere (inradius rounded down)
   --  Standing room: box interiors stand everywhere if the interior height
   --  is at least Stand_Height; round interiors (inscribed sphere of radius
   --  ri = inradius - Wall) put the deck 1 m below the centre, where the head
   --  room sqrt (ri**2 - p**2) + 1 m reaches 2.0 m out to the radius
   --  p = sqrt (ri**2 - 1 m**2); below ri = 1 m there is no standing room.

   function Fixed_Radius (Kind : Hull_Shape) return Boolean is (Kind /= Sphere);

   function Has_Standing_Room (G : Geometry) return Boolean is
     (G.Deck_Half > 0 and then G.Head_Room >= Stand_Height);

   -- INV: Shape_Data_Consistent
   --  For every kind the enclosing radius covers every half extent (and the
   --  half diagonal of box shapes), the deck lies inside the hull, standing
   --  room is a pure function of the dimensions (head room at least 2.0 m
   --  where the deck is usable), and the default cube has the documented
   --  exact radius.

end Ufo_Kern.Shapes;
