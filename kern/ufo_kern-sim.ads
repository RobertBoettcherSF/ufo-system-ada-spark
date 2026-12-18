--  One simulation tick.
--
--  Order inside Step: commands with a slot number outside 1 .. 6 are refused
--  first; then human commands slot by slot (1 to 6), in list order inside a
--  slot; then the AI of every AI slot; then motion of every occupied craft
--  (rotation, translation, way, then the contacts with the sea below and the
--  sector top); then the tick counter. Every command gives one event; every
--  contact and every destruction gives one event too.
with Ufo_Kern.Worlds; use Ufo_Kern.Worlds;
with Ufo_Kern.Commands; use Ufo_Kern.Commands;

package Ufo_Kern.Sim with SPARK_Mode, Pure is

   Max_Events : constant := Max_Commands + 6 * Max_Slots;

   type Event_Kind is
     (Command_Result,    --  one per command: Kind, Source, Reason
      Surface_Contact,   --  the craft touched the sea; Value: hull damage
      Top_Contact,       --  the craft touched the sector top (no damage)
      Craft_Destroyed,   --  the hull reached 0
      Recorder_Full,     --  a flight test stopped because its record is full
      Bubble_Collapse,   --  warp bubble collapsed; Value: hull damage
      Heat_Damage);      --  excess medium-transit heat damaged the hull; Value: hull damage

   type Event is record
      Slot   : I64;
      What   : Event_Kind;
      Kind   : Command_Kind;   --  Command_Result only, else Noop
      Source : Source_Kind;    --  Command_Result only, else From_Human
      Reason : Refusal;        --  None: accepted (and for every other event)
      Value  : I64;
   end record;

   Damage_Step : constant := 15_625;
   --  um per tick of downward speed at a sea contact per hull point lost
   --  (1 point per m/s; game parameter).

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
   --  velocity of the new tick, after the motion law), except that a
   --  contact puts the craft back onto the surface it touched.

   -- INV: Contact_Is_An_Event
   --  When the enclosing sphere of a craft would end below the sea surface
   --  (Ufo_Kern.Sea at the new tick), it is put onto the surface, a downward
   --  speed turns into half of it upwards, its vertical acceleration becomes 0
   --  and it loses one hull point per m/s of downward speed; at the sector top
   --  it is put below the top and stops rising, without damage. Each contact
   --  gives exactly one event (Surface_Contact with the damage, or
   --  Top_Contact); no contact, no event.

   -- INV: Destroyed_Is_Final
   --  A craft whose hull reaches 0 is Destroyed: it stops (velocity, wanted
   --  velocity, acceleration and rates 0), keeps its place and attitude, a
   --  running flight test or Auto ends in Manual (a flight test marks its
   --  export ready), one Craft_Destroyed event is given, and from then on
   --  every command for it except Noop and Set_Slot_Controller is refused
   --  with Craft_Destroyed and nothing about it changes.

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
