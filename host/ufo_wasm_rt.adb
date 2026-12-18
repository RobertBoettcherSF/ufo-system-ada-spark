with Ufo_Last_Chance;

package body Ufo_Wasm_Rt is

   use System.Storage_Elements;
   use type System.Address;

   Pool_Size : constant Storage_Count := 4_096;
   Pool      : Storage_Array (1 .. Pool_Size) with Alignment => 16;
   Top       : Storage_Offset := 0;

   Overflow_Msg : constant String := "ufo_wasm_rt.adb" & ASCII.NUL;

   procedure SS_Mark (Out_Ptr : System.Address; Unused : U32) is
      pragma Unreferenced (Unused);
      Saved : U32 with Address => Out_Ptr, Import;
   begin
      Saved := U32 (Top);
   end SS_Mark;

   procedure SS_Release (A, B : U32) is
      pragma Unreferenced (B);
   begin
      if Storage_Offset (A) <= Top then
         Top := Storage_Offset (A);
      end if;
   end SS_Release;

   function SS_Allocate
     (Addr_Out     : System.Address;
      Storage_Size : Storage_Count;
      Alignment    : Storage_Count) return System.Address
   is
      Align : constant Storage_Offset :=
        (if Alignment > 0 then Storage_Offset (Alignment) else 1);
      Rem_A : constant Storage_Offset := Top mod Align;
      Start : constant Storage_Offset :=
        (if Rem_A = 0 then Top else Top + (Align - Rem_A));
      Next  : constant Storage_Offset := Start + Storage_Offset (Storage_Size);
      Slot  : System.Address with Address => Addr_Out, Import;
      Res   : System.Address;
   begin
      if Next > Pool_Size then
         Ufo_Last_Chance.Last_Chance_Handler (Overflow_Msg'Address, 42);
      end if;
      Res := Pool (Start + 1)'Address;
      if Addr_Out /= System.Null_Address then
         Slot := Res;
      end if;
      Top := Next;
      return Res;
   end SS_Allocate;

end Ufo_Wasm_Rt;
