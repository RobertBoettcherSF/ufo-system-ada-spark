with Ufo_Base.Codec;
with Ufo_Base.Hash;
with Ufo_Base.Ints;
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;
with Ufo_Kern.Attitude;
with Ufo_Kern.Motion;
with Ufo_Kern.Shapes;

package body Ufo_Kern.Save with SPARK_Mode => Off is
   --  Body outside SPARK for now (nested procedures with side effects);
   --  the contracts in the specification are checked at run time (-gnata).

   type Value_Array is array (1 .. Value_Count) of I64;

   function B (V : Boolean) return I64 is (if V then 1 else 0);

   procedure Encode (W : World; Data : out Encoded_World) is
      Vals : Value_Array := [others => 0];
      N    : Natural := 0;
      Pos  : Positive := 1;

      procedure Put (V : I64) is
      begin
         N := N + 1;
         Vals (N) := V;
      end Put;

      procedure Put3 (X, Y, Z : I64) is
      begin
         Put (X);
         Put (Y);
         Put (Z);
      end Put3;

      --  The next value written is field F of slot S (keeps the field
      --  table in the specification honest).
      procedure Field_Is (S : Slot_Index; F : Positive) is
      begin
         pragma Assert (N + 1 = Index (S, F));
      end Field_Is;
   begin
      Put (Magic);
      Put (Format_Version);
      Put (W.Tick);
      Put (Ufo_Base.Ints.To_I64 (W.Seed));
      Put (Ufo_Base.Ints.To_I64 (W.Rng_State));
      Put3 (W.Wind.X, W.Wind.Y, W.Wind.Z);
      for S in Slot_Index loop
         declare
            L : Slot renames W.Slots (S);
            C : Craft renames L.Ship;
         begin
            Field_Is (S, F_Kind);
            Put (Controller_Kind'Pos (L.Kind));
            Put (AI_Profile'Pos (L.Profile));
            Put (C.Radius);
            Put (Hull_Shape'Pos (C.Shape));
            Field_Is (S, F_Position);
            Put3 (C.Position.X, C.Position.Y, C.Position.Z);
            Put3 (C.Velocity.X, C.Velocity.Y, C.Velocity.Z);
            Put3 (C.Accel_State.X, C.Accel_State.Y, C.Accel_State.Z);
            Put3 (C.Demand.X, C.Demand.Y, C.Demand.Z);
            Put3 (C.Hull_Accel.X, C.Hull_Accel.Y, C.Hull_Accel.Z);
            Field_Is (S, F_Attitude);
            Put (C.Attitude.W);
            Put3 (C.Attitude.X, C.Attitude.Y, C.Attitude.Z);
            Put3 (C.Rates.X, C.Rates.Y, C.Rates.Z);
            Put3 (C.Rate_Target.X, C.Rate_Target.Y, C.Rate_Target.Z);
            Put3 (C.Rate_Accel.X, C.Rate_Accel.Y, C.Rate_Accel.Z);
            Field_Is (S, F_Hull);
            Put (C.Hull);
            Put (Performance'Pos (C.Profile));
            Put (Flight_Mode'Pos (C.Mode));
            Put (B (C.Has_Destination));
            Put3 (C.Destination.X, C.Destination.Y, C.Destination.Z);
            Put (Destination_Kind'Pos (C.Dest_Kind));
            Put (Auto_Phase'Pos (C.Phase));
            Field_Is (S, F_Test_Seed);
            Put (Ufo_Base.Ints.To_I64 (C.Test_Seed));
            Put (C.Test_Ticks);
            Put (C.Test_Samples);
            Put (B (C.Export_Ready));
            Put (Ufo_Base.Ints.To_I64 (C.Prog_Rng));
            Put (Manoeuvre_Kind'Pos (C.Man_Kind));
            Put (C.Man_Step);
            for P of C.Man_Par loop
               Put (P);
            end loop;
            Field_Is (S, F_Leader);
            Put (C.Leader);
            Put (Corner'Pos (C.Place));
            Put (Leader_Place'Pos (C.Leader_At));
            Put (C.Spacing);
            Put (C.Heading_X);
            Put (C.Heading_Y);
            Field_Is (S, F_Low_Obs);
            Put (B (C.Low_Observability));
            Put (C.Detection_Range);
            for K in Sensor_Kind loop
               Put (Sensor_Response'Pos (C.Sensors (K)));
            end loop;
            Field_Is (S, F_Transit);
            Put (Transit_Mode'Pos (C.Transit));
            Put (B (C.Warp_On));
            Put (C.Bubble_R);
            Put (C.Bubble_S);
            Put (C.Warp_T);
            Put (C.Reactor);
            Put (C.Hardening);
            Put (C.Hull_Heat);
            Put (C.Heat_Dmg_Acc);
            Put (C.Clock_Lag);
         end;
      end loop;
      pragma Assert (N = Value_Count);
      Data := [others => 0];
      for V of Vals loop
         Ufo_Base.Codec.Put_I64 (Data, Pos, V);
      end loop;
   end Encode;

   procedure Decode (Data      : Encoded_World;
                     W         : out World;
                     Status    : out Decode_Status;
                     Bad_Index : out Natural)
   is
      Vals : Value_Array;
      Pos  : Positive := 1;
      Idx  : Positive := 1;
      R    : World := New_World (0, [1 => Human, others => Empty]);
      V    : I64;

      --  Reads the next value into V; on the first value outside Lo .. Hi
      --  the decode is refused (Status, Bad_Index) and V is set to Lo so that
      --  the scan can finish; R is then thrown away.
      procedure Take (Lo, Hi : I64) is
      begin
         V := Vals (Idx);
         if Status = Ok and then V not in Lo .. Hi then
            Status := Bad_Value;
            Bad_Index := Idx;
         end if;
         if Status /= Ok then
            V := Lo;
         end if;
         Idx := Idx + 1;
      end Take;

      procedure Take_Coord (C : out Coord) is
      begin
         Take (Coord'First, Coord'Last);
         C := V;
      end Take_Coord;

      procedure Take_Speed (C : out Speed) is
      begin
         Take (Speed'First, Speed'Last);
         C := V;
      end Take_Speed;

      procedure Take_Rate (C : out Rate) is
      begin
         Take (Rate'First, Rate'Last);
         C := V;
      end Take_Rate;

      procedure Take_Part (C : out Quat_Part) is
      begin
         Take (Quat_Part'First, Quat_Part'Last);
         C := V;
      end Take_Part;

      procedure Take_Accel (C : out Accel) is
      begin
         Take (Accel'First, Accel'Last);
         C := V;
      end Take_Accel;

      procedure Take_Delta_V (C : out Delta_V) is
      begin
         Take (Delta_V'First, Delta_V'Last);
         C := V;
      end Take_Delta_V;

      procedure Take_Rate_Delta (C : out Rate_Delta) is
      begin
         Take (Rate_Delta'First, Rate_Delta'Last);
         C := V;
      end Take_Rate_Delta;

      procedure Take_Bool (C : out Boolean) is
      begin
         Take (0, 1);
         C := V = 1;
      end Take_Bool;

      procedure Take_Bits (C : out U64) is
      begin
         C := Ufo_Base.Ints.To_U64 (Vals (Idx));
         Idx := Idx + 1;
      end Take_Bits;
   begin
      for I in Vals'Range loop
         Ufo_Base.Codec.Get_I64 (Data, Pos, Vals (I));
      end loop;
      Status := Ok;
      Bad_Index := 0;
      if Vals (1) /= Magic then
         Status := Bad_Magic;
         Bad_Index := 1;
      elsif Vals (2) /= Format_Version then
         Status := Bad_Version;
         Bad_Index := 2;
      else
         Idx := 3;
         Take (Tick_Count'First, Tick_Count'Last);
         R.Tick := V;
         Take_Bits (R.Seed);
         Take_Bits (R.Rng_State);
         Take_Speed (R.Wind.X);
         Take_Speed (R.Wind.Y);
         Take_Speed (R.Wind.Z);
         for S in Slot_Index loop
            declare
               L : Slot renames R.Slots (S);
               C : Craft renames L.Ship;
            begin
               Take (0, Controller_Kind'Pos (Controller_Kind'Last));
               L.Kind := Controller_Kind'Val (V);
               Take (0, AI_Profile'Pos (AI_Profile'Last));
               L.Profile := AI_Profile'Val (V);
               Take (Radius_Range'First, Radius_Range'Last);
               C.Radius := V;
               Take (0, Hull_Shape'Pos (Hull_Shape'Last));
               C.Shape := Hull_Shape'Val (V);
               if Status = Ok and then Ufo_Kern.Shapes.Fixed_Radius (C.Shape)
                 and then C.Radius /= Ufo_Kern.Shapes.Geometry_Of (C.Shape, 1).Enclosing
               then
                  Status := Bad_Value;
                  Bad_Index := Index (S, F_Radius);
               end if;
               Take_Coord (C.Position.X);
               Take_Coord (C.Position.Y);
               Take (-Sea_Bound, Sector_Top);
               C.Position.Z := V;
               Take_Speed (C.Velocity.X);
               Take_Speed (C.Velocity.Y);
               Take_Speed (C.Velocity.Z);
               Take_Accel (C.Accel_State.X);
               Take_Accel (C.Accel_State.Y);
               Take_Accel (C.Accel_State.Z);
               Take_Speed (C.Demand.X);
               Take_Speed (C.Demand.Y);
               Take_Speed (C.Demand.Z);
               Take_Delta_V (C.Hull_Accel.X);
               Take_Delta_V (C.Hull_Accel.Y);
               Take_Delta_V (C.Hull_Accel.Z);
               Take_Part (C.Attitude.W);
               Take_Part (C.Attitude.X);
               Take_Part (C.Attitude.Y);
               Take_Part (C.Attitude.Z);
               if Status = Ok and then not Ufo_Kern.Attitude.Is_Unit (C.Attitude) then
                  Status := Bad_Value;
                  Bad_Index := Index (S, F_Attitude);
               end if;
               Take_Rate (C.Rates.X);
               Take_Rate (C.Rates.Y);
               Take_Rate (C.Rates.Z);
               Take_Rate (C.Rate_Target.X);
               Take_Rate (C.Rate_Target.Y);
               Take_Rate (C.Rate_Target.Z);
               Take_Rate_Delta (C.Rate_Accel.X);
               Take_Rate_Delta (C.Rate_Accel.Y);
               Take_Rate_Delta (C.Rate_Accel.Z);
               Take (Hull_Range'First, Hull_Range'Last);
               C.Hull := V;
               Take (0, Performance'Pos (Performance'Last));
               C.Profile := Performance'Val (V);
               if Status = Ok
                 and then (abs C.Accel_State.X > Ufo_Kern.Motion.Limits_Of (C.Profile).Accel_Max
                           or else abs C.Accel_State.Y > Ufo_Kern.Motion.Limits_Of (C.Profile).Accel_Max
                           or else abs C.Accel_State.Z > Ufo_Kern.Motion.Limits_Of (C.Profile).Accel_Max)
               then
                  Status := Bad_Value;
                  Bad_Index := Index (S, F_Accel);
               end if;
               Take (0, Flight_Mode'Pos (Flight_Mode'Last));
               C.Mode := Flight_Mode'Val (V);
               Take_Bool (C.Has_Destination);
               Take_Coord (C.Destination.X);
               Take_Coord (C.Destination.Y);
               Take (0, Sector_Top);
               C.Destination.Z := V;
               Take (0, Destination_Kind'Pos (Destination_Kind'Last));
               C.Dest_Kind := Destination_Kind'Val (V);
               Take (0, Auto_Phase'Pos (Auto_Phase'Last));
               C.Phase := Auto_Phase'Val (V);
               Take_Bits (C.Test_Seed);
               Take (Test_Count'First, Test_Count'Last);
               C.Test_Ticks := V;
               Take (Test_Count'First, Test_Count'Last);
               C.Test_Samples := V;
               Take_Bool (C.Export_Ready);
               Take_Bits (C.Prog_Rng);
               Take (0, Manoeuvre_Kind'Pos (Manoeuvre_Kind'Last));
               C.Man_Kind := Manoeuvre_Kind'Val (V);
               if Status = Ok and then C.Mode = Flight_Test and then C.Man_Kind = None then
                  Status := Bad_Value;
                  Bad_Index := Index (S, F_Man_Kind);
               end if;
               Take (Test_Count'First, Test_Count'Last);
               C.Man_Step := V;
               for P of C.Man_Par loop
                  Take (Param'First, Param'Last);
                  P := V;
               end loop;
               Take (Leader_Index'First, Leader_Index'Last);
               C.Leader := V;
               Take (0, Corner'Pos (Corner'Last));
               C.Place := Corner'Val (V);
               Take (0, Leader_Place'Pos (Leader_Place'Last));
               C.Leader_At := Leader_Place'Val (V);
               Take (Spacing_Range'First, Spacing_Range'Last);
               C.Spacing := V;
               if Status = Ok
                 and then (C.Leader = I64 (S)
                           or else (C.Leader = 0) /= (C.Place = No_Corner)
                           or else (C.Leader = 0) /= (C.Spacing = 0)
                           or else C.Spacing in 1 .. 999_999)
               then
                  Status := Bad_Value;
                  Bad_Index := Index (S, F_Leader);
               end if;
               Take_Part (C.Heading_X);
               Take_Part (C.Heading_Y);
               if Status = Ok
                 and then abs (C.Heading_X * C.Heading_X + C.Heading_Y * C.Heading_Y - Q_One * Q_One)
                            > Ufo_Kern.Attitude.Norm_Tolerance
               then
                  Status := Bad_Value;
                  Bad_Index := Index (S, F_Heading);
               end if;
               Take_Bool (C.Low_Observability);
               Take (Detection_Distance'First, Detection_Distance'Last);
               C.Detection_Range := V;
               for K in Sensor_Kind loop
                  Take (0, Sensor_Response'Pos (Sensor_Response'Last));
                  C.Sensors (K) := Sensor_Response'Val (V);
               end loop;
               Take (0, Transit_Mode'Pos (Transit_Mode'Last));
               C.Transit := Transit_Mode'Val (V);
               Take_Bool (C.Warp_On);
               Take (Bubble_Radius'First, Bubble_Radius'Last);
               C.Bubble_R := V;
               Take (Bubble_Wall'First, Bubble_Wall'Last);
               C.Bubble_S := V;
               Take (Warp_Throttle'First, Warp_Throttle'Last);
               C.Warp_T := V;
               Take (Reactor_Energy'First, Reactor_Energy'Last);
               C.Reactor := V;
               Take (Hardening_Level'First, Hardening_Level'Last);
               C.Hardening := V;
               Take (Heat_Level'First, Heat_Level'Last);
               C.Hull_Heat := V;
               Take (Heat_Accum'First, Heat_Accum'Last);
               C.Heat_Dmg_Acc := V;
               Take (Clock_Lag_Range'First, Clock_Lag_Range'Last);
               C.Clock_Lag := V;
            end;
         end loop;
         pragma Assert (Idx = Value_Count + 1);
         if Status = Ok and then Occupied (R) = 0 then
            Status := Bad_Value;
            Bad_Index := Header_Values + 1;  --  kind of slot 1
         end if;
      end if;
      if Status = Ok then
         W := R;
      else
         W := New_World (0, [1 => Human, others => Empty]);
      end if;
   end Decode;

   function World_Hash (W : World) return U64 is
      Data : Encoded_World;
   begin
      Encode (W, Data);
      return Ufo_Base.Hash.Of_Bytes (Data);
   end World_Hash;

end Ufo_Kern.Save;
