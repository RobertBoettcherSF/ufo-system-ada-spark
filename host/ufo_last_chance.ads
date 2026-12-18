--  Last-chance handler for the WASM build (D-003).
--  Reports exception message / file name and line number to the JS host.
with System;

package Ufo_Last_Chance is

   procedure Last_Chance_Handler (Msg : System.Address; Line : Integer)
     with Export, Convention => C,
          External_Name => "__gnat_last_chance_handler",
          No_Return;

end Ufo_Last_Chance;
