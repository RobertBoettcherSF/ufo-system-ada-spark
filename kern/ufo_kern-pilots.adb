with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;

package body Ufo_Kern.Pilots with SPARK_Mode is

   procedure Decide (W : World; S : Slot_Index; C : out Command; Has_Command : out Boolean) is
      Ship : Craft renames W.Slots (S).Ship;
   begin
      C := (Slot => I64 (S), Kind => Noop, P1 => 0, P2 => 0, P3 => 0, P4 => 0);
      case W.Slots (S).Profile is
         when Idle =>
            Has_Command := Ship.Mode = Manual
              and then (Ship.Demand /= Zero_Speed or else Ship.Rate_Target /= Zero_Rate);
            if Has_Command then
               C.Kind := Hold_Station;
            end if;
      end case;
   end Decide;

end Ufo_Kern.Pilots;
