/* Programs run from DDR, like the "Basic" linker preset of Monitor Program
   (.text from the start of DDR). On Zynq the first 1 MB of the address map
   is OCM/reserved, so DDR code starts at 0x00100000.
   The program's own code goes first, the compiler's support code after it. */
ENTRY(_start)
MEMORY { DDR (rwx) : ORIGIN = 0x00100000, LENGTH = 511M }
SECTIONS
{
  .vectors : ALIGN(32) { *(.vectors) } > DDR
  .text    : { *(EXCLUDE_FILE(*crt*.o *libc.a:* *libgcc.a:*) .text*) *(.text*) *(.rodata*) } > DDR
  .data    : { *(.data*) } > DDR
  .bss     : { *(.bss*) *(COMMON) } > DDR
  /DISCARD/ : { *(.note.gnu.build-id) }
  __stack_svc = 0x1FFFFFF0;     /* top of DDR, like .stack 0x3FFFFFF8 on DE1-SoC */
  __stack_irq = 0x1FFFEFF0;
}
