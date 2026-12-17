--  The sea surface at the bottom of the sector: a sum of three travelling
--  waves. All wave numbers are game parameters chosen for the look of the
--  scene, not measured data.
package Ufo_Kern.Sea with SPARK_Mode, Pure is

   -- INV: Sea_Height_Pure
   --  The height depends only on the world seed, the place and the tick:
   --  the same arguments give the same height, nothing is stored.

   -- INV: Sea_Height_Bounded
   --  The height never leaves -Sea_Bound .. Sea_Bound (the wave amplitudes
   --  add up to 1.02 m, the rest is room for rounding).
   function Height (Seed : U64; X, Y : Coord; Tick : Tick_Count) return I64
     with Post => abs Height'Result <= Sea_Bound;
   --  Height of the sea surface above the mean sea level, in um.

end Ufo_Kern.Sea;
