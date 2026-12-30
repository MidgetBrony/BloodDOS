ENTRY(_start)
SECTIONS
{
  . = 0x100;
  .text : { *(.text.start) *(.text .text.*) }
  .rodata : { *(.rodata .rodata.*) }
  .data : { *(.data .data.*) }
  .bss : { __bss_start = .; *(.bss .bss.*) *(COMMON) __bss_end = .; }
  __stack_floor = ALIGN(4) + 4096;
  .symtab 0 : { *(.symtab) }
  .shstrtab 0 : { *(.shstrtab) }
  .strtab 0 : { *(.strtab) }
  /DISCARD/ : { *(.eh_frame*) *(.comment*) *(.note*) *(.llvm_addrsig*) }
  ASSERT(__stack_floor <= 0xfffc, "COM image plus minimum stack exceeds 64 KiB segment")
}
