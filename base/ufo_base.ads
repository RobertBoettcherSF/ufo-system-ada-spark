--  Basic types shared by the kernel: 64-bit integers, 64-bit modular words, bytes.
--  No floating point anywhere below this package.
package Ufo_Base with SPARK_Mode, Pure is
   type I64 is range -(2**63) .. 2**63 - 1;
   type U64 is mod 2**64;
   type Byte is mod 2**8;
   type Byte_Array is array (Positive range <>) of Byte;
end Ufo_Base;
