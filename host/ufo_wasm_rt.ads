--  Minimal static secondary stack for the WASM build (no dynamic heap).
--  Only needed by Ufo_Kern.Flight_Record.Name_Of (<= 16-byte strings).
--  Overflow reports through the last-chance handler (D-003).
with Interfaces;
with System;
with System.Storage_Elements;

package Ufo_Wasm_Rt is

   subtype U32 is Interfaces.Unsigned_32;

   procedure SS_Mark (Out_Ptr : System.Address; Unused : U32)
     with Export, Convention => C,
          External_Name => "system__secondary_stack__ss_mark";

   procedure SS_Release (A, B : U32)
     with Export, Convention => C,
          External_Name => "system__secondary_stack__ss_release";

   function SS_Allocate
     (Addr_Out     : System.Address;
      Storage_Size : System.Storage_Elements.Storage_Count;
      Alignment    : System.Storage_Elements.Storage_Count) return System.Address
     with Export, Convention => C,
          External_Name => "system__secondary_stack__ss_allocate";

end Ufo_Wasm_Rt;
