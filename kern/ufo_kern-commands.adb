with Ufo_Base.Rng;
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;
with Ufo_Kern.Attitude;
with Ufo_Kern.Motion;
with Ufo_Kern.Shapes;
with Ufo_Kern.Metric;
with Ufo_Kern.Guidance;
with Ufo_Kern.Manoeuvres;
with Ufo_Base.Ints;

package body Ufo_Kern.Commands with SPARK_Mode is

   function In_Coord (V : I64) return Boolean is (V in Coord'First .. Coord'Last);

   function Is_Host_Command (K : Command_Kind) return Boolean is
     (K in Set_Slot_Controller | Set_Formation | Set_AI_Profile | Set_Low_Observability | Set_Sensor_Effect);

   function Formation_Refusal (W : World; S : Slot_Index; C : Command) return Refusal is
   begin
      if C.P1 = 0 then
         return (if C.P2 = 0 and then C.P3 = 0 and then C.P4 = 0 then None else Out_Of_Range);
      elsif C.P1 not in 1 .. Max_Slots or else C.P2 not in 1 .. 4 or else C.P3 not in 0 .. 1
        or else C.P4 not in 1_000_000 .. Spacing_Range'Last
      then
         return Out_Of_Range;
      end if;
      declare
         Ld    : constant Slot_Index := Slot_Index (C.P1);
         Place : constant Corner := Corner'Val (C.P2);
         At_L  : constant Leader_Place := Leader_Place'Val (C.P3);
      begin
         if Ld = S or else W.Slots (Ld).Kind = Empty or else W.Slots (Ld).Ship.Leader /= 0
           or else (At_L = At_Front and then Place = Front)
         then
            return Bad_Formation;
         end if;
         for K in Slot_Index loop
            if K /= S and then W.Slots (K).Kind /= Empty then
               declare
                  F : Craft renames W.Slots (K).Ship;
               begin
                  if F.Leader = I64 (S) then
                     return Bad_Formation;   --  the follower already leads others
                  elsif F.Leader = C.P1
                    and then (F.Place = Place or else F.Leader_At /= At_L or else F.Spacing /= C.P4)
                  then
                     return Bad_Formation;
                  end if;
               end;
            end if;
         end loop;
      end;
      return None;
   end Formation_Refusal;

   function Validate (W : World; C : Command; Source : Source_Kind) return Refusal is
   begin
      if C.Slot not in 1 .. Max_Slots then
         return Bad_Slot;
      end if;
      declare
         L : Slot renames W.Slots (Slot_Index (C.Slot));
         M : constant Flight_Mode := L.Ship.Mode;
         P : constant Ufo_Kern.Motion.Limits := Ufo_Kern.Motion.Limits_Of (L.Ship.Profile);
      begin
         if C.Kind = Set_Slot_Controller then
            if Source /= From_Human then
               return Wrong_Controller;
            elsif C.P1 not in 0 .. 2 then
               return Out_Of_Range;
            elsif C.P1 = 0 and then L.Kind /= Empty and then Occupied (W) = 1 then
               return Last_Occupied_Slot;
            end if;
            return None;
         end if;
         if Is_Host_Command (C.Kind) and then Source /= From_Human then
            return Wrong_Controller;
         elsif L.Kind = Empty then
            return Empty_Slot;
         elsif not Is_Host_Command (C.Kind) and then (Source = From_Human) /= (L.Kind = Human) then
            return Wrong_Controller;
         elsif Is_Destroyed (L.Ship) and then C.Kind /= Noop then
            return Craft_Destroyed;
         end if;
         case C.Kind is
            when Noop | Set_Slot_Controller =>
               return None;
            when Set_Translation =>
               if M /= Manual then
                  return Computer_Has_Control;
               elsif abs C.P1 > Demand_Limit or else abs C.P2 > Demand_Limit
                 or else abs C.P3 > Demand_Limit
                 or else Ufo_Base.Ints.Hypot3 (C.P1, C.P2, C.P3) > P.Max_Speed
               then
                  return Out_Of_Range;
               end if;
               return None;
            when Set_Rotation =>
               if M /= Manual then
                  return Computer_Has_Control;
               elsif abs C.P1 > P.Turn_Max or else abs C.P2 > P.Turn_Max
                 or else abs C.P3 > P.Turn_Max
               then
                  return Out_Of_Range;
               end if;
               return None;
            when Hold_Station =>
               return (if M /= Manual then Computer_Has_Control else None);
            when Set_Destination =>
               if M = Flight_Test then
                  return Mode_Busy;
               elsif not (In_Coord (C.P1) and then In_Coord (C.P2))
                 or else C.P4 not in 0 .. 1
                 or else (C.P4 = 1 and then C.P3 /= 0)
                 or else (C.P4 = 0 and then C.P3 not in Ufo_Kern.Guidance.Air_Low .. Ufo_Kern.Guidance.Air_High)
               then
                  return Out_Of_Range;
               end if;
               return None;
            when Toggle_Auto =>
               if M = Flight_Test then
                  return Mode_Busy;
               elsif M = Manual and then not L.Ship.Has_Destination and then L.Ship.Leader = 0 then
                  return No_Destination;
               end if;
               return None;
            when Toggle_Flight_Test =>
               return (if M = Auto then Mode_Busy else None);
            when Set_Formation =>
               return Formation_Refusal (W, Slot_Index (C.Slot), C);
            when Set_AI_Profile =>
               return (if C.P1 in 0 .. AI_Profile'Pos (AI_Profile'Last) then None else Out_Of_Range);
            when Set_Low_Observability =>
               return (if C.P1 in 0 .. 1 and then C.P2 in Detection_Distance'Range then None else Out_Of_Range);
            when Set_Sensor_Effect =>
               return (if C.P1 in 0 .. Sensor_Kind'Pos (Sensor_Kind'Last)
                         and then C.P2 in 0 .. Sensor_Response'Pos (Sensor_Response'Last)
                       then None else Out_Of_Range);
            when Set_Hull_Shape =>
               if W.Tick /= 0 then
                  return Not_New_Game;
               elsif C.P1 not in 0 .. Hull_Shape'Pos (Hull_Shape'Last)
                 or else (if C.P1 = Hull_Shape'Pos (Sphere) then C.P2 not in 1_000_000 .. Radius_Range'Last
                          else C.P2 /= 0)
               then
                  return Out_Of_Range;
               end if;
               return None;
            when Set_Performance =>
               if M /= Manual then
                  return Computer_Has_Control;
               elsif C.P1 not in 0 .. Performance'Pos (Performance'Last) then
                  return Out_Of_Range;
               elsif L.Ship.Velocity /= Zero_Speed or else L.Ship.Demand /= Zero_Speed
                 or else L.Ship.Accel_State /= (0, 0, 0)
                 or else L.Ship.Rates /= Zero_Rate or else L.Ship.Rate_Target /= Zero_Rate
               then
                  return Not_At_Rest;
               end if;
               return None;
            when Select_Mode =>
               if C.P1 not in 0 .. Transit_Mode'Pos (Transit_Mode'Last) then
                  return Out_Of_Range;
               end if;
               declare
                  Alt_M : constant I64 := (L.Ship.Position.Z - L.Ship.Radius) / 1_000_000;
                  NM    : constant Transit_Mode := Transit_Mode'Val (C.P1);
                  Max_T : constant I64 := Ufo_Kern.Metric.Max_Throttle (NM, Alt_M);
               begin
                  if Max_T < 0 then
                     return Interlock_Violated;
                  elsif L.Ship.Warp_On and then (Max_T = 0 or else L.Ship.Warp_T > Max_T) then
                     return Interlock_Violated;
                  end if;
               end;
               return None;
            when Set_Warp =>
               if C.P1 not in 0 .. 1
                 or else C.P2 not in Bubble_Radius
                 or else C.P3 not in Bubble_Wall
                 or else C.P4 not in Warp_Throttle
               then
                  return Out_Of_Range;
               end if;
               if C.P1 = 1 then
                  declare
                     Alt_M : constant I64 := (L.Ship.Position.Z - L.Ship.Radius) / 1_000_000;
                     Max_T : constant I64 := Ufo_Kern.Metric.Max_Throttle (L.Ship.Transit, Alt_M);
                  begin
                     if Max_T <= 0 or else C.P4 > Max_T then
                        return Interlock_Violated;
                     end if;
                  end;
               end if;
               return None;
            when Set_Hardening =>
               if C.P1 not in Hardening_Level then
                  return Out_Of_Range;
               end if;
               return None;
         end case;
      end;
   end Validate;

   procedure Apply (W : in out World; C : Command) is
      S : constant Slot_Index := Slot_Index (C.Slot);
      L : Slot renames W.Slots (S);
      K : Controller_Kind;
      V : U64;

      procedure Hold is
      begin
         L.Ship.Demand := Zero_Speed;
         L.Ship.Rate_Target := Zero_Rate;
      end Hold;
   begin
      case C.Kind is
         when Noop =>
            null;
         when Set_Translation =>
            L.Ship.Demand := Ufo_Kern.Attitude.To_World (L.Ship.Attitude, (C.P1, C.P2, C.P3));
         when Set_Rotation =>
            L.Ship.Rate_Target := (C.P1, C.P2, C.P3);
         when Hold_Station =>
            Hold;
         when Set_Slot_Controller =>
            K := Controller_Kind'Val (C.P1);
            if K /= L.Kind and then (K = Empty or else L.Kind = Empty) then
               L.Ship := New_Craft (S);
               L.Profile := Idle;
            end if;
            if K = Empty then
               --  Followers of a leaving craft leave the formation.
               for F in Slot_Index loop
                  if W.Slots (F).Ship.Leader = I64 (S) then
                     W.Slots (F).Ship.Leader := 0;
                     W.Slots (F).Ship.Place := No_Corner;
                     W.Slots (F).Ship.Leader_At := At_Centre;
                     W.Slots (F).Ship.Spacing := 0;
                  end if;
               end loop;
            end if;
            L.Kind := K;
         when Set_Destination =>
            L.Ship.Has_Destination := True;
            L.Ship.Destination := (C.P1, C.P2, C.P3);
            L.Ship.Dest_Kind := Destination_Kind'Val (C.P4);
            if L.Ship.Mode = Auto then
               L.Ship.Phase := Cruise;
            end if;
         when Toggle_Auto =>
            Hold;
            if L.Ship.Mode = Manual then
               L.Ship.Mode := Auto;
               L.Ship.Phase := Cruise;
            else
               L.Ship.Mode := Manual;
               L.Ship.Phase := Idle;
            end if;
         when Toggle_Flight_Test =>
            Hold;
            if L.Ship.Mode = Manual then
               Ufo_Base.Rng.Next (W.Rng_State, V);
               L.Ship.Mode := Flight_Test;
               L.Ship.Test_Seed := V;
               L.Ship.Test_Ticks := 0;
               L.Ship.Test_Samples := 0;
               L.Ship.Export_Ready := False;
               L.Ship.Prog_Rng := V;
               Ufo_Kern.Manoeuvres.Start (L.Ship);
            else
               L.Ship.Mode := Manual;
               L.Ship.Export_Ready := True;
            end if;
         when Set_Performance =>
            L.Ship.Profile := Performance'Val (C.P1);
         when Set_Formation =>
            if C.P1 = 0 then
               L.Ship.Leader := 0;
               L.Ship.Place := No_Corner;
               L.Ship.Leader_At := At_Centre;
               L.Ship.Spacing := 0;
            else
               L.Ship.Leader := C.P1;
               L.Ship.Place := Corner'Val (C.P2);
               L.Ship.Leader_At := Leader_Place'Val (C.P3);
               L.Ship.Spacing := C.P4;
            end if;
         when Set_AI_Profile =>
            L.Profile := AI_Profile'Val (C.P1);
         when Set_Low_Observability =>
            L.Ship.Low_Observability := C.P1 = 1;
            L.Ship.Detection_Range := C.P2;
         when Set_Sensor_Effect =>
            L.Ship.Sensors (Sensor_Kind'Val (C.P1)) := Sensor_Response'Val (C.P2);
         when Set_Hull_Shape =>
            L.Ship.Shape := Hull_Shape'Val (C.P1);
            L.Ship.Radius :=
              Ufo_Kern.Shapes.Geometry_Of (L.Ship.Shape, (if C.P1 = Hull_Shape'Pos (Sphere) then C.P2 else 1)).Enclosing;
         when Select_Mode =>
            L.Ship.Transit := Transit_Mode'Val (C.P1);
         when Set_Warp =>
            L.Ship.Warp_On := C.P1 = 1;
            L.Ship.Bubble_R := C.P2;
            L.Ship.Bubble_S := C.P3;
            L.Ship.Warp_T := (if C.P1 = 1 then C.P4 else 0);
         when Set_Hardening =>
            L.Ship.Hardening := C.P1;
      end case;
   end Apply;

end Ufo_Kern.Commands;
