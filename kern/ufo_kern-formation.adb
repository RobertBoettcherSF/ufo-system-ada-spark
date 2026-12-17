with Ufo_Base.Ints; use Ufo_Base.Ints;
with Ufo_Kern.Motion;
with Ufo_Kern.Guidance;

package body Ufo_Kern.Formation with SPARK_Mode is

   function Place_Of (Leader, Follower : Craft) return Position_Vec is
      S  : constant I64 := Follower.Spacing;
      HX : constant I64 := Leader.Heading_X;
      HY : constant I64 := Leader.Heading_Y;
      --  s * h in um (Q30 heading).
      FX : constant I64 := Floor_Div (S * HX, 2**30);
      FY : constant I64 := Floor_Div (S * HY, 2**30);
      CX : constant I64 := (if Follower.Leader_At = At_Front then Leader.Position.X - FX else Leader.Position.X);
      CY : constant I64 := (if Follower.Leader_At = At_Front then Leader.Position.Y - FY else Leader.Position.Y);
   begin
      return
        (case Follower.Place is
            when Front | No_Corner => (CX + FX, CY + FY, Leader.Position.Z),
            when Rear  => (CX - FX, CY - FY, Leader.Position.Z),
            when Left  => (CX - FY, CY + FX, Leader.Position.Z),
            when Right => (CX + FY, CY - FX, Leader.Position.Z));
   end Place_Of;

   procedure Steer (Leader : Craft; Leader_Present : Boolean; C : in out Craft) is
   begin
      C.Rate_Target := Zero_Rate;
      if not Leader_Present then
         C.Demand := Zero_Speed;
         return;
      end if;
      declare
         T  : constant Position_Vec := Place_Of (Leader, C);
         Dx : constant I64 := T.X - C.Position.X;
         Dy : constant I64 := T.Y - C.Position.Y;
         Dz : constant I64 := T.Z - C.Position.Z;
         D  : constant I64 := (if abs Dx > 2**40 or else abs Dy > 2**40 or else abs Dz > 2**40
                               then 2**41 else Hypot3 (Dx, Dy, Dz));
         S  : constant I64 :=
           I64'Min (Ufo_Kern.Motion.Limits_Of (C.Profile).Max_Speed / 4, Ufo_Kern.Guidance.Allowed_Speed (D, C));
         K  : constant Speed_Vec := Ufo_Kern.Guidance.Toward (Dx, Dy, Dz, S);
      begin
         C.Demand := (Leader.Velocity.X + K.X, Leader.Velocity.Y + K.Y, Leader.Velocity.Z + K.Z);
      end;
   end Steer;

end Ufo_Kern.Formation;
