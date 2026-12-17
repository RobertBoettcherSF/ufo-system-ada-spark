--  SPDX-License-Identifier: MIT
--  Copyright (c) 2026 Carbon & Code (Robert Boettcher)
--
--  Generator of the README picture docs/img/readme-hero.svg: a side-view
--  cutaway of the default craft (a dark 2.5 m cube inside a clear sphere
--  that touches its eight corners) with two 1.87 m crew figures for scale.
--  Usage: readme_hero <output .svg>. The output is deterministic (fixed
--  seed, two decimals); tools/check_readme_hero.sh compares it byte for
--  byte with the committed file. Floating point is fine here: this is a
--  build tool, not game state.
with Ada.Command_Line;
with Ada.Text_IO;          use Ada.Text_IO;
with Ada.Long_Float_Text_IO;
with Ada.Strings;
with Ada.Strings.Fixed;
with Ada.Numerics;
with Ada.Numerics.Long_Elementary_Functions;
use Ada.Numerics.Long_Elementary_Functions;

procedure Readme_Hero is
   type U32 is mod 2 ** 32;
   Seed  : constant U32 := 20_261_217;
   State : U32 := Seed;

   function Rand return Long_Float is
   begin
      State := State * 1_664_525 + 1_013_904_223;
      return Long_Float (State) / 4_294_967_296.0;
   end Rand;

   function Img (X : Long_Float) return String is
      S : String (1 .. 32);
   begin
      Ada.Long_Float_Text_IO.Put (S, X, Aft => 2, Exp => 0);
      return Ada.Strings.Fixed.Trim (S, Ada.Strings.Both);
   end Img;

   Pi : constant Long_Float := Ada.Numerics.Pi;

   --  Craft and scene geometry
   W          : constant Long_Float := 1200.0;
   H          : constant Long_Float := 600.0;
   Px_Per_M   : constant Long_Float := 64.0;
   Edge_M     : constant Long_Float := 2.5;    --  cube outer edge
   Wall_M     : constant Long_Float := 0.1;    --  cube wall
   Person_M   : constant Long_Float := 1.87;
   Gap_M      : constant Long_Float := 0.5;    --  sphere bottom above sea
   Sphere_D_M : constant Long_Float := Edge_M * Sqrt (3.0);
   Inner_M    : constant Long_Float := Edge_M - 2.0 * Wall_M;
   Cx         : constant Long_Float := 600.0;
   Cy         : constant Long_Float := 296.0;
   Sph_R      : constant Long_Float := Sphere_D_M / 2.0 * Px_Per_M;
   Half_O     : constant Long_Float := Edge_M / 2.0 * Px_Per_M;
   Half_I     : constant Long_Float := Inner_M / 2.0 * Px_Per_M;
   Floor_Y    : constant Long_Float := Cy + Half_I;
   Ceil_Y     : constant Long_Float := Cy - Half_I;
   Person_H   : constant Long_Float := Person_M * Px_Per_M;
   Head_Top   : constant Long_Float := Floor_Y - Person_H;
   Sea_Y      : constant Long_Float := Cy + Sph_R + Gap_M * Px_Per_M;
   Bub_R      : constant Long_Float := 215.0;  --  schematic
   Bub_Wall   : constant Long_Float := 26.0;   --  schematic
   Fig_1      : constant Long_Float := Cx - 0.5 * Px_Per_M;
   Fig_2      : constant Long_Float := Cx + 0.5 * Px_Per_M;

   Amber : constant String := "#f2b84b";
   Cyan  : constant String := "#4fd8f0";
   Ink   : constant String := "#dce8f5";
   Glass : constant String := "#e6faff";
   Font  : constant String :=
     "system-ui, -apple-system, 'Segoe UI', Roboto, " &
     "'Helvetica Neue', Arial, sans-serif";
   Dim   : constant String :=
     "stroke=""" & Amber & """ stroke-width=""0.8""";
   Arrows : constant String :=
     " marker-start=""url(#ma)"" marker-end=""url(#ma)""";
   Ext   : constant String :=
     "stroke=""" & Amber & """ stroke-width=""0.7"" stroke-opacity=""0.6"""
     & " stroke-dasharray=""2 3""";

   F : File_Type;

   procedure L (S : String) is
   begin
      Put_Line (F, S);
   end L;

   procedure Line (X1, Y1, X2, Y2 : Long_Float; Attr : String) is
   begin
      L ("<line x1=""" & Img (X1) & """ y1=""" & Img (Y1) & """ x2="""
         & Img (X2) & """ y2=""" & Img (Y2) & """ " & Attr & "/>");
   end Line;

   procedure Circle (X, Y, R : Long_Float; Attr : String) is
   begin
      L ("<circle cx=""" & Img (X) & """ cy=""" & Img (Y) & """ r="""
         & Img (R) & """ " & Attr & "/>");
   end Circle;

   procedure Text (X, Y : Long_Float; Content, Attr : String) is
   begin
      L ("<text x=""" & Img (X) & """ y=""" & Img (Y) & """ " & Attr
         & ">" & Content & "</text>");
   end Text;

   procedure V_Text (X, Y : Long_Float; Content, Attr : String) is
   begin
      L ("<text x=""" & Img (X) & """ y=""" & Img (Y) & """ transform="""
         & "rotate(-90 " & Img (X) & " " & Img (Y) & ")"" "
         & "text-anchor=""middle"" " & Attr & ">" & Content & "</text>");
   end V_Text;

   function Square (Cxs, Cys, Half : Long_Float) return String is
   begin
      return "M" & Img (Cxs - Half) & "," & Img (Cys - Half) & " H"
        & Img (Cxs + Half) & " V" & Img (Cys + Half) & " H"
        & Img (Cxs - Half) & " Z";
   end Square;

   procedure Label (Tx, Ty, Lx, Ly : Long_Float; Content : String;
                    Anchor : String) is
      Off : constant Long_Float := (if Anchor = "end" then -6.0 else 6.0);
   begin
      Line (Tx, Ty, Lx, Ly,
            "stroke=""" & Ink & """ stroke-opacity=""0.55"" " &
            "stroke-width=""0.8""");
      Circle (Tx, Ty, 1.8, "fill=""" & Ink & """");
      Text (Lx + Off, Ly + 4.0, Content,
            "font-size=""13"" fill=""" & Ink & """ text-anchor="""
            & Anchor & """");
   end Label;

   type Pt is record
      X, Y : Long_Float;
   end record;
   type Pt_List is array (Positive range <>) of Pt;

   --  Standing figure outline in metres: x from body axis, y up from feet.
   Figure : constant Pt_List :=
     [(-0.06, 1.63), (-0.22, 1.53), (-0.26, 1.38), (-0.27, 0.90),
      (-0.22, 0.90), (-0.20, 1.30), (-0.18, 0.95), (-0.17, 0.0),
      (-0.05, 0.0), (-0.03, 0.82), (0.03, 0.82), (0.05, 0.0),
      (0.17, 0.0), (0.18, 0.95), (0.20, 1.30), (0.22, 0.90),
      (0.27, 0.90), (0.26, 1.38), (0.22, 1.53), (0.06, 1.63)];
   Head_R_M : constant Long_Float := 0.115;

   procedure Person (X0 : Long_Float) is
   begin
      Put (F, "<path fill=""#ffffff"" fill-opacity=""0.92"" d=""");
      for I in Figure'Range loop
         Put (F, (if I = Figure'First then "M" else " L")
              & Img (X0 + Figure (I).X * Px_Per_M) & ","
              & Img (Floor_Y - Figure (I).Y * Px_Per_M));
      end loop;
      L (" Z""/>");
      Circle (X0, Floor_Y - (Person_M - Head_R_M) * Px_Per_M,
              Head_R_M * Px_Per_M, "fill=""#ffffff"" fill-opacity=""0.92""");
   end Person;

   --  Inset frame (view along a face diagonal)
   Ix : constant Long_Float := 1075.0;
   Iy : constant Long_Float := 183.0;
   Is_Scale : constant Long_Float := 20.0;
begin
   if Ada.Command_Line.Argument_Count /= 1 then
      Put_Line (Standard_Error, "usage: readme_hero <output .svg>");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;
   Create (F, Out_File, Ada.Command_Line.Argument (1));
   L ("<svg xmlns=""http://www.w3.org/2000/svg"" viewBox=""0 0 1200 600"""
      & " width=""1200"" height=""600"" font-family=""" & Font & """"
      & " role=""img"" aria-label=""Side-view cutaway of a dark 2.5 m cube"
      & " inside a clear sphere, two standing crew members inside,"
      & " hovering above the sea within a warp bubble"">");
   L ("<title>UFO System flight simulator: what you fly</title>");

   L ("<defs>");
   L ("<radialGradient id=""sky"" cx=""50%"" cy=""38%"" r=""80%"">"
      & "<stop offset=""0"" stop-color=""#11244c""/>"
      & "<stop offset=""0.55"" stop-color=""#081127""/>"
      & "<stop offset=""1"" stop-color=""#03060f""/></radialGradient>");
   L ("<linearGradient id=""sea"" x1=""0"" y1=""0"" x2=""0"" y2=""1"">"
      & "<stop offset=""0"" stop-color=""#0d3a62""/>"
      & "<stop offset=""0.45"" stop-color=""#07203f""/>"
      & "<stop offset=""1"" stop-color=""#030b18""/></linearGradient>");
   L ("<radialGradient id=""glow"" gradientUnits=""userSpaceOnUse"" cx="""
      & Img (Cx) & """ cy=""" & Img (Cy) & """ r=""" & Img (Bub_R) & """>"
      & "<stop offset=""0"" stop-color=""" & Cyan & """ stop-opacity=""0""/>"
      & "<stop offset=""0.7"" stop-color=""" & Cyan
      & """ stop-opacity=""0.02""/>"
      & "<stop offset=""0.87"" stop-color=""" & Cyan
      & """ stop-opacity=""0.10""/>"
      & "<stop offset=""1"" stop-color=""" & Cyan
      & """ stop-opacity=""0.22""/></radialGradient>");
   L ("<radialGradient id=""glass"" gradientUnits=""userSpaceOnUse"" cx="""
      & Img (Cx - 0.35 * Sph_R) & """ cy=""" & Img (Cy - 0.4 * Sph_R)
      & """ r=""" & Img (1.5 * Sph_R) & """>"
      & "<stop offset=""0"" stop-color=""#ffffff"" stop-opacity=""0.10""/>"
      & "<stop offset=""0.6"" stop-color=""#bfefff"" stop-opacity=""0.03""/>"
      & "<stop offset=""1"" stop-color=""#bfefff"" stop-opacity=""0.08""/>"
      & "</radialGradient>");
   L ("<marker id=""ma"" viewBox=""0 0 10 10"" refX=""9"" refY=""5"""
      & " markerWidth=""7"" markerHeight=""7"""
      & " orient=""auto-start-reverse""><path d=""M1,1 L9,5 L1,9"""
      & " fill=""none"" stroke=""" & Amber
      & """ stroke-width=""1.5""/></marker>");
   L ("<marker id=""mc"" viewBox=""0 0 10 10"" refX=""8"" refY=""5"""
      & " markerWidth=""8"" markerHeight=""8"""
      & " orient=""auto-start-reverse""><path d=""M0,1 L9,5 L0,9 Z"""
      & " fill=""" & Cyan & """/></marker>");
   L ("<clipPath id=""above""><rect x=""0"" y=""0"" width="""
      & Img (W) & """ height=""" & Img (Sea_Y) & """/></clipPath>");
   L ("<clipPath id=""below""><rect x=""0"" y=""" & Img (Sea_Y)
      & """ width=""" & Img (W) & """ height=""" & Img (H - Sea_Y)
      & """/></clipPath>");
   L ("</defs>");

   --  Sky and star field (fixed seed)
   L ("<rect width=""1200"" height=""600"" fill=""url(#sky)""/>");
   L ("<g fill=""#ffffff"">");
   for I in 1 .. 220 loop
      declare
         X  : constant Long_Float := Rand * W;
         Y  : constant Long_Float := Rand * (Sea_Y - 12.0);
         R  : constant Long_Float := 0.35 + Rand ** 3 * 1.1;
         Op : constant Long_Float := 0.2 + Rand * 0.6;
         D  : constant Long_Float := Sqrt ((X - Cx) ** 2 + (Y - Cy) ** 2);
      begin
         if D > Bub_R + 14.0
           and then not (X < 440.0 and then Y < 104.0)
           and then not (X > 978.0 and then Y > 118.0 and then Y < 282.0)
         then
            Circle (X, Y, R, "fill-opacity=""" & Img (Op) & """");
         end if;
      end;
   end loop;
   L ("</g>");

   --  Sea
   L ("<rect x=""0"" y=""" & Img (Sea_Y) & """ width=""1200"" height="""
      & Img (H - Sea_Y) & """ fill=""url(#sea)""/>");
   for J in 1 .. 46 loop
      declare
         T   : constant Long_Float := Rand;
         Y   : constant Long_Float := Sea_Y + 8.0 + T ** 1.6 * 100.0;
         X   : constant Long_Float := Rand * W;
         Len : constant Long_Float := 8.0 + T * 34.0 + Rand * 10.0;
      begin
         Line (X, Y, X + Len, Y,
               "stroke=""#6fc3df"" stroke-opacity="""
               & Img (0.10 + 0.14 * (1.0 - T)) & """ stroke-width=""1""");
      end;
   end loop;
   Line (0.0, Sea_Y, W, Sea_Y,
         "stroke=""#7fd0ea"" stroke-opacity=""0.85"" stroke-width=""1.2""");

   --  Warp bubble (schematic)
   L ("<g clip-path=""url(#above)"">");
   Circle (Cx, Cy, Bub_R, "fill=""url(#glow)""");
   Circle (Cx, Cy, Bub_R - Bub_Wall / 2.0,
           "fill=""none"" stroke=""" & Cyan & """ stroke-opacity=""0.10"""
           & " stroke-width=""" & Img (Bub_Wall) & """");
   Circle (Cx, Cy, Bub_R, "fill=""none"" stroke=""" & Cyan
           & """ stroke-opacity=""0.75"" stroke-width=""1.2""");
   Circle (Cx, Cy, Bub_R - Bub_Wall, "fill=""none"" stroke=""" & Cyan
           & """ stroke-opacity=""0.45"" stroke-width=""0.9"""
           & " stroke-dasharray=""5 5""");
   L ("</g>");
   L ("<g clip-path=""url(#below)"" fill=""none"" stroke=""" & Cyan
      & """ stroke-dasharray=""3 6"">");
   Circle (Cx, Cy, Bub_R, "stroke-opacity=""0.35"" stroke-width=""1""");
   Circle (Cx, Cy, Bub_R - Bub_Wall,
           "stroke-opacity=""0.2"" stroke-width=""0.8""");
   L ("</g>");

   --  Clear sphere (thin transparent shell, cut in half)
   Circle (Cx, Cy, Sph_R, "fill=""url(#glass)"" stroke=""" & Glass
           & """ stroke-opacity=""0.85"" stroke-width=""1.3""");
   Circle (Cx, Cy, Sph_R - 3.0, "fill=""none"" stroke=""" & Glass
           & """ stroke-opacity=""0.30"" stroke-width=""0.8""");
   declare
      A1 : constant Long_Float := 115.0 * Pi / 180.0;
      A2 : constant Long_Float := 160.0 * Pi / 180.0;
      Rh : constant Long_Float := Sph_R - 8.0;
   begin
      L ("<path d=""M" & Img (Cx + Rh * Cos (A1)) & ","
         & Img (Cy - Rh * Sin (A1)) & " A" & Img (Rh) & "," & Img (Rh)
         & " 0 0 0 " & Img (Cx + Rh * Cos (A2)) & ","
         & Img (Cy - Rh * Sin (A2)) & """ fill=""none"" stroke=""#ffffff"""
         & " stroke-opacity=""0.45"" stroke-width=""2"""
         & " stroke-linecap=""round""/>");
   end;

   --  Cube interior (back face seen through the cut) and wall section
   L ("<path d=""" & Square (Cx, Cy, Half_I)
      & """ fill=""#0a0f19""/>");
   for K in 1 .. 2 loop
      declare
         Off : constant Long_Float :=
           -Half_I + Long_Float (K) * 2.0 * Half_I / 3.0;
      begin
         Line (Cx + Off, Ceil_Y, Cx + Off, Floor_Y,
               "stroke=""#8fa6c2"" stroke-opacity=""0.10""");
         Line (Cx - Half_I, Cy + Off, Cx + Half_I, Cy + Off,
               "stroke=""#8fa6c2"" stroke-opacity=""0.10""");
      end;
   end loop;
   L ("<path fill-rule=""evenodd"" fill=""#2a3039"" stroke=""#a9bccf"""
      & " stroke-width=""0.9"" d=""" & Square (Cx, Cy, Half_O) & " "
      & Square (Cx, Cy, Half_I) & """/>");

   --  Vertical axis
   Line (Cx, Cy - Bub_R + 30.0, Cx, Cy - Half_O,
         "stroke=""" & Ink & """ stroke-opacity=""0.35"""
         & " stroke-width=""0.8"" stroke-dasharray=""6 4 1 4""");
   Line (Cx, Ceil_Y, Cx, Floor_Y,
         "stroke=""" & Ink & """ stroke-opacity=""0.18"""
         & " stroke-width=""0.8"" stroke-dasharray=""6 4 1 4""");

   --  Crew, true scale, side by side
   Person (Fig_1);
   Person (Fig_2);

   --  Dimension: person height (outside the cube, left)
   declare
      Dx : constant Long_Float := Cx - 96.0;
   begin
      Line (Fig_1 - 4.0, Head_Top, Dx - 4.0, Head_Top, Ext);
      Line (Cx - Half_I, Floor_Y, Dx - 4.0, Floor_Y, Ext);
      Line (Dx, Head_Top, Dx, Floor_Y, Dim & Arrows);
      V_Text (Dx - 6.0, (Head_Top + Floor_Y) / 2.0, "1.87 m",
              "font-size=""12"" fill=""" & Amber & """");
   end;

   --  Dimension: headroom (above left figure)
   Line (Fig_1, Ceil_Y, Fig_1, Head_Top - 1.0, Dim & Arrows);

   --  Dimension: cube edge (below the cube)
   declare
      Dy : constant Long_Float := Cy + Half_O + 20.0;
   begin
      Line (Cx - Half_O, Cy + Half_O + 3.0, Cx - Half_O, Dy + 4.0, Ext);
      Line (Cx + Half_O, Cy + Half_O + 3.0, Cx + Half_O, Dy + 4.0, Ext);
      Line (Cx - Half_O, Dy, Cx + Half_O, Dy, Dim & Arrows);
      Text (Cx, Dy + 16.0, "2.5 m",
            "font-size=""12"" fill=""" & Amber & """ text-anchor=""middle""");
   end;

   --  Dimension: sphere diameter (right)
   declare
      Dx : constant Long_Float := Cx + Sph_R + 18.0;
   begin
      Line (Cx + 4.0, Cy - Sph_R, Dx + 5.0, Cy - Sph_R, Ext);
      Line (Cx + 4.0, Cy + Sph_R, Dx + 5.0, Cy + Sph_R, Ext);
      Line (Dx, Cy - Sph_R, Dx, Cy + Sph_R, Dim & Arrows);
      V_Text (Dx + 14.0, Cy, "4.33 m",
              "font-size=""12"" fill=""" & Amber & """");
   end;

   --  Wall thickness marker across the bubble band
   declare
      A  : constant Long_Float := 145.0 * Pi / 180.0;
      Ri : constant Long_Float := Bub_R - Bub_Wall;
   begin
      Line (Cx + Ri * Cos (A), Cy - Ri * Sin (A),
            Cx + Bub_R * Cos (A), Cy - Bub_R * Sin (A),
            "stroke=""" & Amber & """ stroke-width=""0.9""" & Arrows);
      Label (Cx + (Bub_R + 3.0) * Cos (A), Cy - (Bub_R + 3.0) * Sin (A),
             378.0, 150.0, "wall thickness", "end");
   end;

   --  Whitewater patch beneath the craft (procedural)
   L ("<g stroke=""#ffffff"" stroke-linecap=""round"" fill=""#ffffff"">");
   for I in 1 .. 150 loop
      declare
         U  : constant Long_Float := (Rand + Rand + Rand) / 3.0 - 0.5;
         X  : constant Long_Float := Cx + U * 2.0 * 80.0;
         Y  : constant Long_Float := Sea_Y - 1.5 + Rand * 6.5;
         Op : constant Long_Float :=
           (0.35 + 0.6 * (1.0 - 2.0 * abs U)) * (0.6 + 0.4 * Rand);
         S  : constant Long_Float := Rand;
      begin
         if I mod 2 = 0 then
            Line (X, Y, X + 2.0 + S * 7.0, Y + (S - 0.5) * 1.2,
                  "stroke-opacity=""" & Img (Op) & """ stroke-width="""
                  & Img (0.7 + S * 0.8) & """");
         else
            Circle (X, Y, 0.5 + S * 1.1,
                    "stroke=""none"" fill-opacity=""" & Img (Op) & """");
         end if;
      end;
   end loop;
   L ("</g>");

   --  Yaw arrow about the vertical axis
   declare
      Ay : constant Long_Float := Cy - Sph_R - 24.0;
      Rx : constant Long_Float := 42.0;
      Ry : constant Long_Float := 9.0;
   begin
      L ("<path d=""M" & Img (Cx + Rx) & "," & Img (Ay) & " A" & Img (Rx)
         & "," & Img (Ry) & " 0 0 0 " & Img (Cx - Rx) & "," & Img (Ay)
         & """ fill=""none"" stroke=""" & Cyan & """ stroke-opacity=""0.4"""
         & " stroke-width=""1"" stroke-dasharray=""3 3""/>");
      L ("<path d=""M" & Img (Cx - Rx) & "," & Img (Ay) & " A" & Img (Rx)
         & "," & Img (Ry) & " 0 0 0 " & Img (Cx + Rx - 4.0) & ","
         & Img (Ay - 3.0) & """ fill=""none"" stroke=""" & Cyan
         & """ stroke-width=""1.4"" marker-end=""url(#mc)""/>");
      Text (Cx + Rx + 10.0, Ay + 4.0, "yaw",
            "font-size=""13"" fill=""" & Cyan & """");
   end;

   --  Translation arrow
   Line (Cx + Bub_R + 30.0, Cy, Cx + Bub_R + 160.0, Cy,
         "stroke=""" & Cyan & """ stroke-width=""1.6"""
         & " marker-end=""url(#mc)""");
   Text (Cx + Bub_R + 30.0, Cy - 10.0, "translation",
         "font-size=""13"" fill=""" & Cyan & """");

   --  Labels
   declare
      A : constant Long_Float := 40.0 * Pi / 180.0;
   begin
      Label (Cx + Bub_R * Cos (A), Cy - Bub_R * Sin (A), 852.0, 126.0,
             "warp bubble", "start");
      Text (858.0, 146.0, "not to scale",
            "font-size=""11"" font-style=""italic"" fill=""#8fa6c2""");
   end;
   declare
      A : constant Long_Float := 140.0 * Pi / 180.0;
   begin
      Label (Cx + Sph_R * Cos (A), Cy - Sph_R * Sin (A), 378.0, 198.0,
             "clear sphere", "end");
   end;
   Label (Fig_1, (Ceil_Y + Head_Top) / 2.0, 378.0, 238.0,
          "headroom 0.43 m", "end");
   Label (Cx - (Half_O + Half_I) / 2.0, Cy - 20.0, 378.0, 282.0,
          "dark cube, 0.1 m wall", "end");
   Label (Cx - 46.0, Sea_Y + 3.0, 420.0, Sea_Y + 52.0,
          "surface disturbance", "end");

   --  Inset: view along a face diagonal shows the space diagonal
   declare
      Rw : constant Long_Float := Edge_M * Sqrt (2.0) / 2.0 * Is_Scale;
      Rh : constant Long_Float := Edge_M / 2.0 * Is_Scale;
      Ri : constant Long_Float := Sphere_D_M / 2.0 * Is_Scale;
   begin
      L ("<rect x=""985"" y=""116"" width=""180"" height=""172"" rx=""6"""
         & " fill=""#050a16"" fill-opacity=""0.6"" stroke=""#8fa6c2"""
         & " stroke-opacity=""0.35"" stroke-width=""0.8""/>");
      Circle (Ix, Iy, Ri, "fill=""url(#glass)"" stroke=""" & Glass
              & """ stroke-opacity=""0.8"" stroke-width=""1""");
      L ("<rect x=""" & Img (Ix - Rw) & """ y=""" & Img (Iy - Rh)
         & """ width=""" & Img (2.0 * Rw) & """ height=""" & Img (2.0 * Rh)
         & """ fill=""#2a3039"" stroke=""#a9bccf"" stroke-width=""0.8""/>");
      Line (Ix - Rw, Iy + Rh, Ix + Rw, Iy - Rh, Dim & Arrows);
      Circle (Ix - Rw, Iy - Rh, 1.8, "fill=""" & Glass & """");
      Circle (Ix + Rw, Iy - Rh, 1.8, "fill=""" & Glass & """");
      Circle (Ix - Rw, Iy + Rh, 1.8, "fill=""" & Glass & """");
      Circle (Ix + Rw, Iy + Rh, 1.8, "fill=""" & Glass & """");
      Text (Ix, Iy + Ri + 18.0, "corners touch sphere",
            "font-size=""11.5"" fill=""" & Amber & """ text-anchor=""middle""");
      --  Formula d = a * sqrt 3 with a drawn radical sign (no glyph needed)
      Text (Ix - 4.0, Iy + Ri + 34.0, "d = a&#183;",
            "font-size=""12"" fill=""" & Amber & """ text-anchor=""end""");
      L ("<path d=""M" & Img (Ix - 3.0) & "," & Img (Iy + Ri + 28.0) & " L"
         & Img (Ix - 1.0) & "," & Img (Iy + Ri + 26.5) & " L"
         & Img (Ix + 2.0) & "," & Img (Iy + Ri + 34.5) & " L"
         & Img (Ix + 5.0) & "," & Img (Iy + Ri + 22.0) & " H"
         & Img (Ix + 13.0) & """ fill=""none"" stroke=""" & Amber
         & """ stroke-width=""1""/>");
      Text (Ix + 5.5, Iy + Ri + 34.0, "3",
            "font-size=""12"" fill=""" & Amber & """");
      Text (Ix, Iy + Ri + 50.0, "view along a face diagonal",
            "font-size=""10.5"" fill=""#8fa6c2"" text-anchor=""middle""");
   end;

   --  Title and captions
   Text (40.0, 58.0, "UFO System &#8211; flight simulator",
         "font-size=""26"" font-weight=""600"" fill=""#f4fbff""");
   Text (41.0, 84.0, "plain Ada &#183; deterministic &#183; browser",
         "font-size=""15"" fill=""" & Cyan & """ fill-opacity=""0.9""");
   Text (W - 40.0, H - 26.0,
         "rotates without banking, translates without lift or drag",
         "font-size=""15"" font-style=""italic"" fill=""#bfefff"""
         & " text-anchor=""end""");
   Text (40.0, H - 26.0,
         "side-view cutaway, front half removed &#183; craft and crew"
         & " at true scale",
         "font-size=""12"" fill=""#8fa6c2""");
   L ("</svg>");
   Close (F);

   Put_Line ("seed" & U32'Image (Seed));
   Put_Line ("px per m: " & Img (Px_Per_M));
   Put_Line ("sphere d m: " & Img (Sphere_D_M) & " px: " & Img (2.0 * Sph_R));
   Put_Line ("cube edge px: " & Img (2.0 * Half_O)
             & " interior m: " & Img (Inner_M) & " px: " & Img (2.0 * Half_I));
   Put_Line ("figure px: " & Img (Person_H)
             & " headroom m: " & Img (Inner_M - Person_M));
   Put_Line ("figure gap m: " & Img ((Fig_2 - Fig_1) / Px_Per_M - 0.54)
             & " wall clearance m: "
             & Img ((Half_I - (Fig_2 - Cx)) / Px_Per_M - 0.27));
   Put_Line ("sea gap m: " & Img (Gap_M) & " sea y: " & Img (Sea_Y));
end Readme_Hero;
