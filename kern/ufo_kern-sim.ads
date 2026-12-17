--  One simulation tick.
--
--  Order inside Step: commands with a slot number outside 1 .. 6 are refused
--  first; then human commands slot by slot (1 to 6), in list order inside a
--  slot; then the AI of every AI slot; then motion of every occupied craft;
--  then the tick counter. Every command gives one event.
with Ufo_Kern.Worlds; use Ufo_Kern.Worlds;
with Ufo_Kern.Commands; use Ufo_Kern.Commands;

package Ufo_Kern.Sim with SPARK_Mode, Pure is

   Max_Events : constant := Max_Commands + Max_Slots;

   type Event is record
      Slot   : I64;
      Kind   : Command_Kind;
      Source : Source_Kind;
      Reason : Refusal;   --  None: accepted
   end record;

   type Event_Array is array (1 .. Max_Events) of Event;

   type Event_List is record
      Items : Event_Array;
      Count : Natural range 0 .. Max_Events;
   end record;

   function Can_Step (W : World) return Boolean is
     (W.Tick < Tick_Count'Last
      and then (for all S in Slot_Index => W.Slots (S).Ship.Test_Ticks < Tick_Count'Last));
   --  False only after 2**40 ticks (about 545 years of play).

   -- INV: Tick_Is_Exact
   --  Every Step advances the tick by exactly 1 (1/64 s) and moves every
   --  occupied craft by exactly its velocity in micrometres per tick (the
   --  velocity of the new tick, after the motion law).

   -- INV: Command_Order
   --  The result does not depend on how commands of different slots are
   --  interleaved in the list; inside one slot the list order counts.

   -- INV: Interlock_Refuses_Cleanly
   --  A refused command changes nothing in the world; it only gives an
   --  event with its reason.

   -- INV: Rotation_Leaves_Trajectory
   --  Turning the craft does not change its velocity or path: a translation
   --  is turned into the world frame once, when it is given.

   -- INV: Seed_Reproduces_Run
   --  The same seed and the same human commands give the same world and hash
   --  at every tick, including the flight-test seeds drawn from the generator.

   -- INV: Replay_Same_Hash
   --  Saving and loading in the middle of a run and then going on gives the
   --  same hash as running straight through.
   procedure Step (W : in out World; Commands : Command_List; Events : out Event_List)
     with Pre  => Commands'Length <= Max_Commands and then Can_Step (W),
          Post => W.Tick = W.Tick'Old + 1 and then W.Seed = W.Seed'Old
                  and then Occupied (W) >= 1;

end Ufo_Kern.Sim;
