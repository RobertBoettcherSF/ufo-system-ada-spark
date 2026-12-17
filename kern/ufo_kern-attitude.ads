--  Attitude as a unit quaternion in Q30 and its integer-only operations.
package Ufo_Kern.Attitude with SPARK_Mode, Pure is

   Unit_Squared   : constant := 2**60;   --  |q|**2 of a unit quaternion in Q30
   Norm_Tolerance : constant := 2**34;   --  allowed deviation of |q|**2 (relative 1.5e-8)

   function Norm_Squared (Q : Quat) return I64 is
     (Q.W * Q.W + Q.X * Q.X + Q.Y * Q.Y + Q.Z * Q.Z);

   function Is_Unit (Q : Quat) return Boolean is
     (abs (Norm_Squared (Q) - Unit_Squared) <= Norm_Tolerance);

   function To_World (Q : Quat; V : Speed_Vec) return Speed_Vec
     with Pre => Is_Unit (Q)
                 and then abs V.X <= Demand_Limit
                 and then abs V.Y <= Demand_Limit
                 and then abs V.Z <= Demand_Limit;
   --  Turns a craft-frame vector into the world frame (v' = q v q*).

   -- INV: Attitude_Unit_Length
   --  Integrating any rates keeps |q|**2 within Norm_Tolerance of 2**60, for
   --  any number of ticks: the quaternion is renormalised with integer square
   --  roots after every step, so rounding errors cannot pile up.
   procedure Integrate (Q : in out Quat; R : Rate_Vec)
     with Pre  => Is_Unit (Q),
          Post => Is_Unit (Q);
   --  One tick of rotation with craft-frame rates R: q := q (1 + w/2), then
   --  renormalised.

end Ufo_Kern.Attitude;
