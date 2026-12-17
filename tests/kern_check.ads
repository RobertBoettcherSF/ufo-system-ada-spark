--  Small test framework for the kernel tests. Finish sets the exit status.
package Kern_Check is
   procedure Start (Name : String);
   procedure Check (Condition : Boolean; Message : String);
   procedure Finish;
end Kern_Check;
