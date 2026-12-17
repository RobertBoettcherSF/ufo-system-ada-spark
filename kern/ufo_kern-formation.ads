--  The diamond formation: up to four followers on the corners Front,
--  Left, Right and Rear of a diamond, at equal distances (the spacing)
--  from its centre. The leader is at the centre or on the front corner.
--  The frame turns with the leader's travel heading. Spacing is a game
--  parameter (1 m .. 10 km).
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;

package Ufo_Kern.Formation with SPARK_Mode, Pure is

   function Place_Of (Leader, Follower : Craft) return Position_Vec
     with Pre => Follower.Place /= No_Corner;
   --  The corner the follower should be at, at the leader's height.

   procedure Steer (Leader : Craft; Leader_Present : Boolean; C : in out Craft)
     with Pre => C.Leader /= 0 and then C.Place /= No_Corner;
   --  Wanted velocity of a follower: the leader's velocity plus a
   --  correction towards its corner (at most Max_Speed / 4, and slow enough
   --  to stop there). Without a leader (slot empty or destroyed) it holds.
   --  Turn targets become 0.

   -- INV: Formation_Holds
   --  In steady flight of the leader the followers sit on their corners
   --  within 1 m, so their distances to the centre are equal and so are
   --  the distances between neighbours (within 2 m).

end Ufo_Kern.Formation;
