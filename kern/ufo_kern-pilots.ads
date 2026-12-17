--  Computer pilots. They run inside Step and are not logged: given the same
--  world they always decide the same, so replays need only human commands.
with Ufo_Kern.Worlds; use Ufo_Kern.Worlds;
with Ufo_Kern.Commands; use Ufo_Kern.Commands;

package Ufo_Kern.Pilots with SPARK_Mode, Pure is

   procedure Decide (W : World; S : Slot_Index; C : out Command; Has_Command : out Boolean)
     with Pre  => W.Slots (S).Kind = AI,
          Post => (if Has_Command then C.Slot = I64 (S));
   --  Profile Idle: a manual craft that moves or turns is told to hold station.

end Ufo_Kern.Pilots;
