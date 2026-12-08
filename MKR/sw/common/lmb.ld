/* 32 KB LMB BRAM at 0x0: code, data and stack (MKR program
   + data + stack). MicroBlaze starts at 0x0 after reset. */
ENTRY(_start)
MEMORY { BRAM (rwx) : ORIGIN = 0x00000000, LENGTH = 32K }
SECTIONS
{
  .text : { *(.vectors) *(.text*) *(.rodata*) } > BRAM
  .data : { *(.data*) } > BRAM
  .sdata : { *(.sdata*) } > BRAM
  .sdata2 : { *(.sdata2*) } > BRAM
  .bss  : { __bss_start = .; *(.sbss*) *(.bss*) *(COMMON) . = ALIGN(4); __bss_end = .; } > BRAM
  _stack_top = ORIGIN(BRAM) + LENGTH(BRAM);
  _SDA_BASE_ = ADDR(.sdata) + 0x8000;   /* small-data anchors gcc may use */
  _SDA2_BASE_ = ADDR(.sdata2) + 0x8000;
}
