with Ufo_Base.Ints;
with Ufo_Base.Trig;
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;

package body Ufo_Kern.Pilots with SPARK_Mode is

   Patrol_Radius : constant := 2_000_000_000;   --  2 km around the slot's start place
   Patrol_Leg    : constant := 3_840;           --  ticks per waypoint (60 s)

   procedure Decide (W : World; S : Slot_Index; C : out Command; Has_Command : out Boolean) is
      Ship : Craft renames W.Slots (S).Ship;
   begin
      C := (Slot => I64 (S), Kind => Noop, P1 => 0, P2 => 0, P3 => 0, P4 => 0);
      Has_Command := False;
      if Is_Destroyed (Ship) then
         return;
      end if;
      case W.Slots (S).Profile is
         when Idle =>
            Has_Command := Ship.Mode = Manual
              and then (Ship.Demand /= Zero_Speed or else Ship.Rate_Target /= Zero_Rate);
            if Has_Command then
               C.Kind := Hold_Station;
            end if;
         when Patrol =>
            declare
               Home : constant Position_Vec := New_Craft (S).Position;
               K    : constant I64 := W.Tick / Patrol_Leg mod 4;
               A    : constant I64 := Ufo_Base.Ints.To_I64 (W.Seed mod 65_536) + K * 16_384;
               P    : constant Position_Vec :=
                 (Home.X + Ufo_Base.Ints.Floor_Div (Patrol_Radius * Ufo_Base.Trig.Cos (A), 2**30),
                  Home.Y + Ufo_Base.Ints.Floor_Div (Patrol_Radius * Ufo_Base.Trig.Sin (A), 2**30),
                  Home.Z);
            begin
               if Ship.Mode = Flight_Test then
                  null;
               elsif not Ship.Has_Destination or else Ship.Destination /= P or else Ship.Dest_Kind /= In_Air then
                  C := (Slot => I64 (S), Kind => Set_Destination, P1 => P.X, P2 => P.Y, P3 => P.Z, P4 => 0);
                  Has_Command := True;
               elsif Ship.Mode = Manual then
                  C.Kind := Toggle_Auto;
                  Has_Command := True;
               end if;
            end;
         when Follow =>
            if Ship.Leader /= 0 and then Ship.Mode = Manual then
               C.Kind := Toggle_Auto;
               Has_Command := True;
            end if;
      end case;
   end Decide;

end Ufo_Kern.Pilots;
