package body Ufo_Kern.Worlds with SPARK_Mode is

   function Occupied (W : World) return Natural is
      N : Natural := 0;
   begin
      for S in Slot_Index loop
         if W.Slots (S).Kind /= Empty then
            N := N + 1;
         end if;
         pragma Loop_Invariant (N <= Natural (S));
      end loop;
      return N;
   end Occupied;

   function New_World (Seed : U64; Kinds : Kind_Array) return World is
   begin
      return (Tick      => 0,
              Seed      => Seed,
              Rng_State => Seed,
              Wind      => (Default_Wind_X, 0, 0),
              Slots     => [for S in Slot_Index =>
                              (Kind => Kinds (S), Profile => Idle, Ship => New_Craft (S))]);
   end New_World;

end Ufo_Kern.Worlds;
