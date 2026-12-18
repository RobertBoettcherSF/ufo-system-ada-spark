--  Integer-only host ABI (D-004).
--  No game logic lives here: the kernel (Ufo_Kern) remains the single source
--  of game state and rules. Every 64-bit integer crosses the ABI as a pair of
--  32-bit unsigned halves (Lo, Hi) so JavaScript hosts need no i64/BigInt ABI.
with Interfaces;

package Ufo_Host is

   subtype I32 is Interfaces.Integer_32;
   subtype U32 is Interfaces.Unsigned_32;

   ABI_Version : constant I32 := 1;

   function Ufo_ABI_Version return I32
     with Export, Convention => C, External_Name => "ufo_abi_version";

   function Ufo_World_Save_Size return I32
     with Export, Convention => C, External_Name => "ufo_world_save_size";

   function Ufo_Buf_Addr return U32
     with Export, Convention => C, External_Name => "ufo_buf_addr";

   function Ufo_Buf_Cap return I32
     with Export, Convention => C, External_Name => "ufo_buf_cap";

   function Ufo_Init (Seed_Lo, Seed_Hi : U32;
                      S1, S2, S3, S4, S5, S6 : I32) return I32
     with Export, Convention => C, External_Name => "ufo_init";

   function Ufo_Push_Cmd (Slot, Kind : I32;
                          P1_Lo, P1_Hi, P2_Lo, P2_Hi,
                          P3_Lo, P3_Hi, P4_Lo, P4_Hi : U32) return I32
     with Export, Convention => C, External_Name => "ufo_push_cmd";

   function Ufo_Tick (Steps : I32) return I32
     with Export, Convention => C, External_Name => "ufo_tick";

   function Ufo_Tick_Lo return U32
     with Export, Convention => C, External_Name => "ufo_tick_lo";

   function Ufo_Tick_Hi return U32
     with Export, Convention => C, External_Name => "ufo_tick_hi";

   function Ufo_Seed_Lo return U32
     with Export, Convention => C, External_Name => "ufo_seed_lo";

   function Ufo_Seed_Hi return U32
     with Export, Convention => C, External_Name => "ufo_seed_hi";

   function Ufo_Hash_Lo return U32
     with Export, Convention => C, External_Name => "ufo_hash_lo";

   function Ufo_Hash_Hi return U32
     with Export, Convention => C, External_Name => "ufo_hash_hi";

   function Ufo_Slot_Kind (Slot : I32) return I32
     with Export, Convention => C, External_Name => "ufo_slot_kind";

   function Ufo_Craft_Mode (Slot : I32) return I32
     with Export, Convention => C, External_Name => "ufo_craft_mode";

   function Ufo_Craft_Phase (Slot : I32) return I32
     with Export, Convention => C, External_Name => "ufo_craft_phase";

   function Ufo_Craft_Hull (Slot : I32) return I32
     with Export, Convention => C, External_Name => "ufo_craft_hull";

   function Ufo_Craft_Pos_Lo (Slot, Axis : I32) return U32
     with Export, Convention => C, External_Name => "ufo_craft_pos_lo";

   function Ufo_Craft_Pos_Hi (Slot, Axis : I32) return U32
     with Export, Convention => C, External_Name => "ufo_craft_pos_hi";

   function Ufo_Craft_Vel_Lo (Slot, Axis : I32) return U32
     with Export, Convention => C, External_Name => "ufo_craft_vel_lo";

   function Ufo_Craft_Vel_Hi (Slot, Axis : I32) return U32
     with Export, Convention => C, External_Name => "ufo_craft_vel_hi";

   function Ufo_Craft_Att (Slot, Comp : I32) return I32
     with Export, Convention => C, External_Name => "ufo_craft_att";

   function Ufo_Craft_Profile (Slot : I32) return I32
     with Export, Convention => C, External_Name => "ufo_craft_profile";

   function Ufo_Craft_Shape (Slot : I32) return I32
     with Export, Convention => C, External_Name => "ufo_craft_shape";

   function Ufo_Craft_Radius (Slot : I32) return I32
     with Export, Convention => C, External_Name => "ufo_craft_radius";

   function Ufo_Wind (Axis : I32) return I32
     with Export, Convention => C, External_Name => "ufo_wind";

   function Ufo_Event_Count return I32
     with Export, Convention => C, External_Name => "ufo_event_count";

   function Ufo_Event_Slot (Idx : I32) return I32
     with Export, Convention => C, External_Name => "ufo_event_slot";

   function Ufo_Event_What (Idx : I32) return I32
     with Export, Convention => C, External_Name => "ufo_event_what";

   function Ufo_Event_Kind (Idx : I32) return I32
     with Export, Convention => C, External_Name => "ufo_event_kind";

   function Ufo_Event_Source (Idx : I32) return I32
     with Export, Convention => C, External_Name => "ufo_event_source";

   function Ufo_Event_Reason (Idx : I32) return I32
     with Export, Convention => C, External_Name => "ufo_event_reason";

   function Ufo_Event_Value_Lo (Idx : I32) return U32
     with Export, Convention => C, External_Name => "ufo_event_value_lo";

   function Ufo_Event_Value_Hi (Idx : I32) return U32
     with Export, Convention => C, External_Name => "ufo_event_value_hi";

   function Ufo_Rec_Samples (Slot : I32) return I32
     with Export, Convention => C, External_Name => "ufo_rec_samples";

   function Ufo_Rec_Hash_Lo return U32
     with Export, Convention => C, External_Name => "ufo_rec_hash_lo";

   function Ufo_Rec_Hash_Hi return U32
     with Export, Convention => C, External_Name => "ufo_rec_hash_hi";

   function Ufo_Save_World return I32
     with Export, Convention => C, External_Name => "ufo_save_world";

   function Ufo_Load_World (Len : I32) return I32
     with Export, Convention => C, External_Name => "ufo_load_world";

   function Ufo_Save_Recorder return I32
     with Export, Convention => C, External_Name => "ufo_save_recorder";

   function Ufo_Load_Recorder (Len : I32) return I32
     with Export, Convention => C, External_Name => "ufo_load_recorder";

   function Ufo_Export_Record (Slot : I32) return I32
     with Export, Convention => C, External_Name => "ufo_export_record";

   function Ufo_Craft_Has_Dest (Slot : I32) return I32
     with Export, Convention => C, External_Name => "ufo_craft_has_dest";

   function Ufo_Craft_Dest_Lo (Slot, Axis : I32) return U32
     with Export, Convention => C, External_Name => "ufo_craft_dest_lo";

   function Ufo_Craft_Dest_Hi (Slot, Axis : I32) return U32
     with Export, Convention => C, External_Name => "ufo_craft_dest_hi";

   function Ufo_Craft_Dest_Kind (Slot : I32) return I32
     with Export, Convention => C, External_Name => "ufo_craft_dest_kind";

   function Ufo_Craft_Rates (Slot, Axis : I32) return I32
     with Export, Convention => C, External_Name => "ufo_craft_rates";

   function Ufo_Music_Freq (Beat_Lo, Beat_Hi : U32) return I32
     with Export, Convention => C, External_Name => "ufo_music_freq";

   function Ufo_Build_Cockpit (Slot, Throttle_Pct, Spin_On,
                               Event_Code, Event_Val : I32) return I32
     with Export, Convention => C, External_Name => "ufo_build_cockpit";

   function Ufo_Craft_Warp_Info (Slot, Field : I32) return I32
     with Export, Convention => C, External_Name => "ufo_craft_warp_info";

   function Ufo_Energy_Plan (W_Mc, R_Dm, S_Cm, Hardening : I32) return I32
     with Export, Convention => C, External_Name => "ufo_energy_plan";

end Ufo_Host;
