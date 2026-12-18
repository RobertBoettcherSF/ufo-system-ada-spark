with Ufo_Base.Ints;
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;
with Ufo_Kern.Motion;
with Ufo_Kern.Pilots;
with Ufo_Kern.Sea;
with Ufo_Kern.Guidance;
with Ufo_Kern.Formation;
with Ufo_Kern.Manoeuvres;
with Ufo_Kern.Metric;

package body Ufo_Kern.Sim with SPARK_Mode is

   --  The sector wraps around in X and Y: leaving one side enters the other.
   function Wrap (P : I64) return Coord is
     (if P >= Position_Limit then P - 2 * Position_Limit
      elsif P < -Position_Limit then P + 2 * Position_Limit
      else P)
     with Pre => P in -2 * Position_Limit .. 2 * Position_Limit - 1;

   Heading_Speed : constant := 15_625;   --  1 m/s on one axis: the travel heading follows the velocity

   procedure Step (W : in out World; Commands : Command_List; Events : out Event_List) is
      R   : Refusal;
      C   : Command;
      Has : Boolean;

      procedure Note (C : Command; Source : Source_Kind; R : Refusal) is
      begin
         Events.Count := Events.Count + 1;
         Events.Items (Events.Count) :=
           (Slot => C.Slot, What => Command_Result, Kind => C.Kind, Source => Source, Reason => R, Value => 0);
      end Note;

      procedure Note_World (S : Slot_Index; What : Event_Kind; Value : I64) is
      begin
         Events.Count := Events.Count + 1;
         Events.Items (Events.Count) :=
           (Slot => I64 (S), What => What, Kind => Noop, Source => From_Human, Reason => None, Value => Value);
      end Note_World;

      W0 : World;   --  the world before motion: formation guidance reads the leaders here

      procedure Move (S : Slot_Index) is
         Ship   : Craft renames W.Slots (S).Ship;
         V0     : constant Speed_Vec := Ship.Velocity;
         Z         : I64;
         Ground    : I64;
         Damage    : I64;
         Collapsed : Boolean;
         Heat_Dmg  : I64;
         Spent     : I64;
         Recharged : I64;

      begin
         if Is_Destroyed (Ship) then
            return;
         end if;
         if Ship.Mode = Flight_Test then
            Ship.Test_Ticks := Ship.Test_Ticks + 1;
            if Ship.Test_Ticks mod Sample_Interval = 0 then
               Ship.Test_Samples := Ship.Test_Samples + 1;
               if Ship.Test_Samples = Record_Capacity then
                  --  The record is full: the test stops itself, visibly.
                  Ship.Mode := Manual;
                  Ship.Export_Ready := True;
                  Ship.Demand := Zero_Speed;
                  Ship.Rate_Target := Zero_Rate;
                  Note_World (S, Recorder_Full, Record_Capacity);
               end if;
            end if;
         end if;
         if Ship.Leader /= 0 and then Ship.Mode /= Manual then
            declare
               Ld : constant Slot_Index := Slot_Index (Ship.Leader);
            begin
               Ufo_Kern.Formation.Steer
                 (W0.Slots (Ld).Ship, W0.Slots (Ld).Kind /= Empty and then not Is_Destroyed (W0.Slots (Ld).Ship), Ship);
            end;
         elsif Ship.Mode = Auto and then Ship.Has_Destination then
            Ufo_Kern.Guidance.Steer (W.Seed, W.Tick, Ship);
         elsif Ship.Mode = Flight_Test then
            Ufo_Kern.Manoeuvres.Fly (Ship);
         end if;
         Ufo_Kern.Motion.Rotate (Ship);
         if Ship.Mode = Auto and then Ship.Phase = Landed then
            --  The Landed hover follows the sea exactly (no motion law).
            Z := Ufo_Kern.Guidance.Hover_Height (W.Seed, Ship, W.Tick + 1);
            Ship.Velocity := (0, 0, Z - Ship.Position.Z);
            Ship.Accel_State := (0, 0, 0);
            Ship.Hull_Accel := (Ship.Velocity.X - V0.X, Ship.Velocity.Y - V0.Y, Ship.Velocity.Z - V0.Z);
            Ship.Position.Z := Z;
            return;
         end if;
         Ufo_Kern.Motion.Translate (Ship);
         if abs Ship.Velocity.X >= Heading_Speed or else abs Ship.Velocity.Y >= Heading_Speed then
            declare
               --  Scaled up first, so the rounding of the length stays far
               --  below the unit tolerance of the heading.
               X : I64 := Ship.Velocity.X;
               Y : I64 := Ship.Velocity.Y;
               L : I64;
            begin
               while abs X < 2**29 and then abs Y < 2**29 loop
                  X := X * 2;
                  Y := Y * 2;
               end loop;
               L := Ufo_Base.Ints.Hypot3 (X, Y, 0);
               Ship.Heading_X := Ufo_Base.Ints.Floor_Div (X * Q_One, L);
               Ship.Heading_Y := Ufo_Base.Ints.Floor_Div (Y * Q_One, L);
            end;
         end if;
         Ship.Position.X := Wrap (Ship.Position.X + Ship.Velocity.X);
         Ship.Position.Y := Wrap (Ship.Position.Y + Ship.Velocity.Y);
         Z := Ship.Position.Z + Ship.Velocity.Z;
         Ground := Ufo_Kern.Sea.Height (W.Seed, Ship.Position.X, Ship.Position.Y, W.Tick + 1) + Ship.Radius;
         if Z < Ground then
            Damage := (if Ship.Velocity.Z < 0 then (-Ship.Velocity.Z) / Damage_Step else 0);
            Z := Ground;
            if Ship.Velocity.Z < 0 then
               Ship.Velocity.Z := -Ship.Velocity.Z / 2;
            end if;
            Ship.Accel_State.Z := 0;
            Ship.Hull_Accel.Z := Ship.Velocity.Z - V0.Z;
            Note_World (S, Surface_Contact, Damage);
            if Damage >= Ship.Hull then
               Ship.Hull := 0;
            else
               Ship.Hull := Ship.Hull - Damage;
            end if;
         elsif Z > Sector_Top - Ship.Radius then
            Z := Sector_Top - Ship.Radius;
            if Ship.Velocity.Z > 0 then
               Ship.Velocity.Z := 0;
            end if;
            Ship.Accel_State.Z := 0;
            Ship.Hull_Accel.Z := Ship.Velocity.Z - V0.Z;
            Note_World (S, Top_Contact, 0);
         end if;
         Ship.Position.Z := Z;
         Ufo_Kern.Metric.Step_Metric
           (Ship, (Ship.Position.Z - Ship.Radius) / 1_000_000,
            Collapsed, Heat_Dmg, Spent, Recharged);
         pragma Assert (Spent >= 0 and then Recharged >= 0);
         if Collapsed then
            Note_World (S, Bubble_Collapse, Ufo_Kern.Metric.Collapse_Damage);
         end if;
         if Heat_Dmg > 0 then
            Note_World (S, Heat_Damage, Heat_Dmg);
         end if;
         if Is_Destroyed (Ship) then
            Ship.Velocity := Zero_Speed;
            Ship.Demand := Zero_Speed;
            Ship.Accel_State := (0, 0, 0);
            Ship.Rates := Zero_Rate;
            Ship.Rate_Target := Zero_Rate;
            Ship.Rate_Accel := (0, 0, 0);
            if Ship.Mode = Flight_Test then
               Ship.Export_Ready := True;
            end if;
            Ship.Mode := Manual;
            Ship.Phase := Idle;
            Ship.Warp_On := False;
            Ship.Warp_T := 0;
            Ship.Transit := Hover_Hold;
            Note_World (S, Craft_Destroyed, 0);
         end if;
      end Move;
   begin
      Events := (Items => [others => (Slot => 0, What => Command_Result, Kind => Noop, Source => From_Human,
                                      Reason => None, Value => 0)],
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
      W0 := W;
      for S in Slot_Index loop
         if W.Slots (S).Kind /= Empty then
            Move (S);
         end if;
      end loop;
      W.Tick := W.Tick + 1;
   end Step;

end Ufo_Kern.Sim;
