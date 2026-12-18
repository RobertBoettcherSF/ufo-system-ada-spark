with Ufo_Base.Ints; use Ufo_Base.Ints;
with Ufo_Base.Trig;
with Ufo_Kern.Shapes; use Ufo_Kern.Shapes;
with Ufo_Kern.Metric;

package body Ufo_Kern.Crew with SPARK_Mode is

   --  M (i, j) of the rotation matrix of Q (craft to world) in Q30.
   function M (Q : Quat; I, J : Positive) return I64 is
      W : constant I64 := Q.W;
      X : constant I64 := Q.X;
      Y : constant I64 := Q.Y;
      Z : constant I64 := Q.Z;
      function P (A, B : I64) return I64 is (Floor_Div (A * B, 2**29));   --  2 a b in Q30
   begin
      return
        (case I * 3 + J is
            when 4  => Q_One - P (Y, Y) - P (Z, Z),
            when 5  => P (X, Y) - P (W, Z),
            when 6  => P (X, Z) + P (W, Y),
            when 7  => P (X, Y) + P (W, Z),
            when 8  => Q_One - P (X, X) - P (Z, Z),
            when 9  => P (Y, Z) - P (W, X),
            when 10 => P (X, Z) - P (W, Y),
            when 11 => P (Y, Z) + P (W, X),
            when others => Q_One - P (X, X) - P (Y, Y));
   end M;

   --  M (i, j) * V / 2**30 for |V| up to 2**45 without overflow: V is split
   --  into a high part (times 2**28) and a low part.
   function Times (Mij, V : I64) return I64 is
      H : constant I64 := Floor_Div (V, 2**28);
      L : constant I64 := V - H * 2**28;
   begin
      return Floor_Div (Mij * H, 4) + Floor_Div (Mij * L, 2**30);
   end Times;

   function To_Craft (Q : Quat; V : Felt_Vec) return Felt_Vec is
     (X => Times (M (Q, 1, 1), V.X) + Times (M (Q, 2, 1), V.Y) + Times (M (Q, 3, 1), V.Z),
      Y => Times (M (Q, 1, 2), V.X) + Times (M (Q, 2, 2), V.Y) + Times (M (Q, 3, 2), V.Z),
      Z => Times (M (Q, 1, 3), V.X) + Times (M (Q, 2, 3), V.Y) + Times (M (Q, 3, 3), V.Z));

   function Felt (C : Craft; P : Point) return Felt_Vec is
      --  The hull's acceleration: um per tick**2 times 64**2 is um per s**2.
      Hull : constant Felt_Vec :=
        To_Craft (C.Attitude, (C.Hull_Accel.X * 4_096, C.Hull_Accel.Y * 4_096, C.Hull_Accel.Z * 4_096 + G));
      Wx : constant I64 := C.Rates.X;
      Wy : constant I64 := C.Rates.Y;
      Wz : constant I64 := C.Rates.Z;
      --  w x r in Q30 um per tick, scaled down by 2**20.
      Ux : constant I64 := Floor_Div (Wy * P.Z - Wz * P.Y, 2**20);
      Uy : constant I64 := Floor_Div (Wz * P.X - Wx * P.Z, 2**20);
      Uz : constant I64 := Floor_Div (Wx * P.Y - Wy * P.X, 2**20);
      --  w x (w x r): Q30 * Q30 / 2**20 per tick**2; times 4096 / 2**40 is
      --  um per s**2, so divide by 2**28.
      Cx : constant I64 := Floor_Div (Wy * Uz - Wz * Uy, 2**28);
      Cy : constant I64 := Floor_Div (Wz * Ux - Wx * Uz, 2**28);
      Cz : constant I64 := Floor_Div (Wx * Uy - Wy * Ux, 2**28);
      --  a x r: Q30 per tick**2 times um; times 4096 / 2**30, so divide by 2**18.
      Ax : constant I64 := C.Rate_Accel.X;
      Ay : constant I64 := C.Rate_Accel.Y;
      Az : constant I64 := C.Rate_Accel.Z;
      Ex : constant I64 := Floor_Div (Ay * P.Z - Az * P.Y, 2**18);
      Ey : constant I64 := Floor_Div (Az * P.X - Ax * P.Z, 2**18);
      Ez : constant I64 := Floor_Div (Ax * P.Y - Ay * P.X, 2**18);
   begin
      return (Hull.X + Cx + Ex, Hull.Y + Cy + Ey, Hull.Z + Cz + Ez);
   end Felt;

   function Hull (C : Craft) return Geometry is (Geometry_Of (C.Shape, C.Radius));

   function Person_Middle (C : Craft) return Point is
     (0, 0, -Hull (C).Deck_Drop + Person_Height / 2);

   function Length (V : Felt_Vec) return I64 is (Hypot3 (V.X, V.Y, V.Z));

   function Load (C : Craft) return Crew_Load is
      G    : constant Geometry := Hull (C);
      Mid  : constant Felt_Vec := Felt (C, Person_Middle (C));
      Most : I64 := 0;
      Head      : constant Felt_Vec := Felt (C, (0, 0, -G.Deck_Drop + Person_Height));
      Feet      : constant Felt_Vec := Felt (C, (0, 0, -G.Deck_Drop));
      Rigid_Mag : constant I64 := Length (Mid);
      FF        : I64 := 0;
   begin
      for K in I64 range 0 .. 7 loop
         declare
            A  : constant I64 := K * 8_192;   --  eighths of a turn
            Cs : constant I64 := Ufo_Base.Trig.Cos (A);
            Sn : constant I64 := Ufo_Base.Trig.Sin (A);
            --  Square deck: the side midpoints and the corners.
            SX : constant I64 := (if Cs > 2**28 then G.Deck_Half elsif Cs < -2**28 then -G.Deck_Half else 0);
            SY : constant I64 := (if Sn > 2**28 then G.Deck_Half elsif Sn < -2**28 then -G.Deck_Half else 0);
            P  : constant Point :=
              (case G.Deck is
                  when Round  => (Floor_Div (G.Deck_Half * Cs, 2**30), Floor_Div (G.Deck_Half * Sn, 2**30), -G.Deck_Drop),
                  when Square => (SX, SY, -G.Deck_Drop));
         begin
            Most := I64'Max (Most, Length (Felt (C, P)));
         end;
      end loop;
      if C.Warp_On then
         declare
            K          : constant I64 := Ufo_Kern.Metric.Field_K_Ppm (C.Warp_T, True);
            Field_Str  : constant I64 := K - Ufo_Kern.Metric.Ppm_One;
            Scaled_Mag : constant I64 := Rigid_Mag / 1_000;
            Step1      : constant I64 := (Scaled_Mag * Field_Str) / 1_000;
            Denom      : constant I64 := (C.Bubble_R * C.Bubble_S) / 10;
         begin
            FF := (Step1 * 187) / Denom;
         end;
      end if;
      return (Middle     => Mid,
              Magnitude  => Rigid_Mag,
              Edge_Max   => Most,
              Head_Feet  => Length ((Head.X - Feet.X, Head.Y - Feet.Y, Head.Z - Feet.Z)),
              Felt_Field => FF);
   end Load;

end Ufo_Kern.Crew;
