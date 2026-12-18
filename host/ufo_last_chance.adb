package body Ufo_Last_Chance is

   procedure JS_Trap (Msg : System.Address; Line : Integer)
     with Import, Convention => C, External_Name => "ufo_js_trap";

   procedure Last_Chance_Handler (Msg : System.Address; Line : Integer) is
   begin
      JS_Trap (Msg, Line);
      loop
         null;
      end loop;
   end Last_Chance_Handler;

end Ufo_Last_Chance;
