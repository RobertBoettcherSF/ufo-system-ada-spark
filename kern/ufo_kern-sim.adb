with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;
with Ufo_Kern.Attitude;
with Ufo_Kern.Pilots;

package body Ufo_Kern.Sim with SPARK_Mode is

   --  The sector is a torus in M2: leaving one side enters the other.
   function Wrap (P : I64) return Coord is
     (if P >= Position_Limit then P - 2 * Position_Limit
      elsif P < -Position_Limit then P + 2 * Position_Limit
      else P)
     with Pre => P in -2 * Position_Limit .. 2 * Position_Limit - 1;

   procedure Move (Ship : in out Craft) is
   begin
      if Ship.Mode = Flight_Test then
         Ship.Test_Ticks := Ship.Test_Ticks + 1;
         if Ship.Test_Ticks mod Sample_Interval = 0 then
            Ship.Test_Samples := Ship.Test_Samples + 1;
         end if;
      end if;
      Ufo_Kern.Attitude.Integrate (Ship.Attitude, Ship.Rates);
      --  M2: the velocity follows the demand at once (M3 adds the smooth law).
      Ship.Velocity := Ship.Demand;
      Ship.Position := (Wrap (Ship.Position.X + Ship.Velocity.X),
                        Wrap (Ship.Position.Y + Ship.Velocity.Y),
                        Wrap (Ship.Position.Z + Ship.Velocity.Z));
   end Move;

   procedure Step (W : in out World; Commands : Command_List; Events : out Event_List) is
      R   : Refusal;
      C   : Command;
      Has : Boolean;

      procedure Note (C : Command; Source : Source_Kind; R : Refusal) is
      begin
         Events.Count := Events.Count + 1;
         Events.Items (Events.Count) := (Slot => C.Slot, Kind => C.Kind, Source => Source, Reason => R);
      end Note;
   begin
      Events := (Items => [others => (Slot => 0, Kind => Noop, Source => From_Human, Reason => None)],
                 Count => 0);
      for X of Commands loop
         if X.Slot not in 1 .. Max_Slots then
            Note (X, From_Human, Bad_Slot);
         end if;
      end loop;
      for S in Slot_Index loop
         for X of Commands loop
            if X.Slot = I64 (S) then
               R := Validate (W, X, From_Human);
               if R = None then
                  Apply (W, X);
               end if;
               Note (X, From_Human, R);
            end if;
         end loop;
      end loop;
      for S in Slot_Index loop
         if W.Slots (S).Kind = AI then
            Ufo_Kern.Pilots.Decide (W, S, C, Has);
            if Has then
               R := Validate (W, C, From_AI);
               if R = None then
                  Apply (W, C);
               end if;
               Note (C, From_AI, R);
            end if;
         end if;
      end loop;
      for S in Slot_Index loop
         if W.Slots (S).Kind /= Empty then
            Move (W.Slots (S).Ship);
         end if;
      end loop;
      W.Tick := W.Tick + 1;
   end Step;

end Ufo_Kern.Sim;
