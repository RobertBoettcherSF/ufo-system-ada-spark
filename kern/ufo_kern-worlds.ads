--  The whole simulation state: tick, seed, generator, wind and six slots.
--  Rendering, input and network code only read this record; it changes only
--  through Ufo_Kern.Step (or by loading a save).
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;

package Ufo_Kern.Worlds with SPARK_Mode, Pure is

   type Controller_Kind is (Empty, Human, AI);
   type AI_Profile is (Idle, Patrol, Follow);
   --  Idle: hold station. Patrol: fly a loop of four waypoints from the seed.
   --  Follow: switch to Auto to keep the formation place.

   type Slot is record
      Kind    : Controller_Kind;
      Profile : AI_Profile;
      Ship    : Craft;
   end record;

   type Slot_Array is array (Slot_Index) of Slot;
   type Kind_Array is array (Slot_Index) of Controller_Kind;

   type World is record
      Tick      : Tick_Count;
      Seed      : U64;   --  explicit run seed, kept in every save and export
      Rng_State : U64;   --  generator state; starts equal to Seed
      Wind      : Speed_Vec;
      Slots     : Slot_Array;
   end record;

   function Occupied (W : World) return Natural;
   --  Number of slots that are not Empty.

   function New_World (Seed : U64; Kinds : Kind_Array) return World
     with Pre  => (for some K of Kinds => K /= Empty),
          Post => New_World'Result.Tick = 0
                  and then New_World'Result.Seed = Seed
                  and then New_World'Result.Rng_State = Seed
                  and then Occupied (New_World'Result) >= 1;

end Ufo_Kern.Worlds;
