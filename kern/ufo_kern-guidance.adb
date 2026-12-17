with Ufo_Base.Ints; use Ufo_Base.Ints;
with Ufo_Base.Trig;
with Ufo_Kern.Motion;
with Ufo_Kern.Sea;

package body Ufo_Kern.Guidance with SPARK_Mode is

   function Toward (Dx, Dy, Dz, Speed : I64) return Speed_Vec is
      X : I64 := Dx;
      Y : I64 := Dy;
      Z : I64 := Dz;
      L : I64;
   begin
      while abs X > 2**30 or else abs Y > 2**30 or else abs Z > 2**30 loop
         X := X / 2;
         Y := Y / 2;
         Z := Z / 2;
      end loop;
      L := Hypot3 (X, Y, Z);
      if L = 0 then
         return Zero_Speed;
      end if;
      return (Floor_Div (X * Speed, L), Floor_Div (Y * Speed, L), Floor_Div (Z * Speed, L));
   end Toward;

   function Allowed_Speed (Distance : I64; C : Craft) return I64 is
      L : constant Ufo_Kern.Motion.Limits := Ufo_Kern.Motion.Limits_Of (C.Profile);
   begin
      if Distance > 2**40 then
         return L.Cruise;
      end if;
      return I64'Min (L.Cruise,
                      I64'Min (Isqrt (L.Accel_Max * Distance),
                               Distance / (2 * L.Accel_Max / L.Jerk)));
   end Allowed_Speed;

   function Hover_Height (Seed : U64; C : Craft; Tick : Tick_Count) return I64 is
     (Ufo_Kern.Sea.Height (Seed, C.Position.X, C.Position.Y, Tick) + C.Radius + Clearance);

   function Speed_Of (V : Speed_Vec) return I64 is (Hypot3 (V.X, V.Y, V.Z));

   procedure Steer (Seed : U64; Tick : Tick_Count; C : in out Craft) is
      Target_Z : constant I64 :=
        (if C.Dest_Kind = On_Surface then Approach_Height else C.Destination.Z);
      Dx : constant I64 := C.Destination.X - C.Position.X;
      Dy : constant I64 := C.Destination.Y - C.Position.Y;
      Dz : constant I64 := Target_Z - C.Position.Z;
   begin
      case C.Phase is
         when Idle | Cruise | Approach =>
            declare
               D : constant I64 := (if abs Dx > 2**40 or else abs Dy > 2**40 or else abs Dz > 2**40
                                    then 2**41 else Hypot3 (Dx, Dy, Dz));
               S : constant I64 := Allowed_Speed (D, C);
            begin
               if D <= Capture_Radius and then Speed_Of (C.Velocity) <= Capture_Speed then
                  C.Demand := Zero_Speed;
                  C.Phase := (if C.Dest_Kind = On_Surface then Landing else Arrived);
               else
                  C.Demand := Toward (Dx, Dy, Dz, S);
                  C.Phase := (if S = Ufo_Kern.Motion.Limits_Of (C.Profile).Cruise then Cruise else Approach);
               end if;
            end;
         when Arrived =>
            C.Demand := Zero_Speed;
         when Landing =>
            declare
               H_Now  : constant I64 := Hover_Height (Seed, C, Tick);
               H_Next : constant I64 := Hover_Height (Seed, C, Tick + 1);
               Sea_V  : constant I64 := H_Next - H_Now;
               E      : constant I64 := C.Position.Z - H_Now;   --  height above the hover height
               Down   : constant I64 := I64'Min (Descent_Max, Allowed_Speed (abs E, C));
            begin
               if abs E <= Land_Tol and then abs (C.Velocity.Z - Sea_V) <= Touch_Speed
                 and then C.Velocity.X = 0 and then C.Velocity.Y = 0
                 and then C.Accel_State.X = 0 and then C.Accel_State.Y = 0
               then
                  C.Phase := Landed;
                  C.Demand := Zero_Speed;
               else
                  C.Demand := (0, 0, Sea_V + (if E > 0 then -Down else Down));
               end if;
            end;
         when Landed =>
            C.Demand := Zero_Speed;
      end case;
   end Steer;

   function Disturbance_Of (Seed : U64; Height_Above_Sea : I64; Tick : Tick_Count) return Disturbance is
      --  At or below the sea surface counts as height 0.
      H : constant I64 := (if Height_Above_Sea > 0 then Height_Above_Sea else 0);
   begin
      if H >= Disturb_Height then
         return (0, 0);
      end if;
      declare
         Near    : constant I64 := Disturb_Height - H;   --  1 .. Disturb_Height
         Phase   : constant I64 := Tick * 97 mod 65_536 + To_I64 (Seed mod 65_536);
         Flicker : constant I64 := Floor_Div (50 * Ufo_Base.Trig.Sin (Phase), 2**30);   --  -51 .. 50
         Base    : constant I64 := Near * 899 / Disturb_Height;                          --  0 .. 899
      begin
         return (Radius    => Near * (Disturb_Radius / 1_000_000) / (Disturb_Height / 1_000_000),
                 Intensity => Base + 51 + Flicker);
      end;
   end Disturbance_Of;

end Ufo_Kern.Guidance;
