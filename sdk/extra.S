.code16gcc
.section .text,"ax"
.macro SAVE
    pushl %ebp
    movl %esp,%ebp
    pushl %ebx
    pushl %esi
    pushl %edi
    pushw %ds
    pushw %es
.endm
.macro RESTORE
    popw %es
    popw %ds
    popl %edi
    popl %esi
    popl %ebx
    popl %ebp
    retl
.endm
.section .text.dos_read,"ax"
.globl dos_read
dos_read:
    SAVE
    movb $1,%ah
    int $0x21
    movzbl %al,%eax
    RESTORE
.section .text.dos_putchar,"ax"
.globl dos_putchar
dos_putchar:
    SAVE
    movl 8(%ebp),%edx
    movb $2,%ah
    int $0x21
    RESTORE
.section .text.dos_key_pending,"ax"
.globl dos_key_pending
dos_key_pending:
    SAVE
    movb $1,%ah
    int $0x16
    setnz %al
    movzbl %al,%eax
    RESTORE
.section .text.dos_key_read,"ax"
.globl dos_key_read
dos_key_read:
    SAVE
    xorb %ah,%ah
    int $0x16
    movzwl %ax,%eax
    RESTORE
.section .text.dos_ticks,"ax"
.globl dos_ticks
dos_ticks:
    SAVE
    xorb %ah,%ah
    int $0x1a
    movzwl %cx,%eax
    shll $16,%eax
    movw %dx,%ax
    RESTORE
.section .text.dos_arg_len,"ax"
.globl dos_arg_len
dos_arg_len:
    movzbl 0x80,%eax
    retl
.section .text.dos_arg_byte,"ax"
.globl dos_arg_byte
dos_arg_byte:
    movl 4(%esp),%ecx
    movzbl 0x80,%eax
    cmpl %eax,%ecx
    jae 1f
    movzbl 0x81(%ecx),%eax
    retl
1:  movl $256,%eax
    retl
/* A bounded DOS pathname. Copy exactly the slice and append NUL.
   Empty paths, embedded NUL and >127 bytes are rejected. */
.section .bss,"aw",@nobits
pathbuf: .space 128
readbuf: .space 1
.section .text,"ax"
.section .text.dos_open,"ax"
.globl dos_open
dos_open:
    SAVE
    movw $0x3d00,%bx
    jmp path_common
.section .text.dos_create_new,"ax"
.globl dos_create_new
dos_create_new:
    SAVE
    movw $0x5b00,%bx
path_common:
    movl 12(%ebp),%ecx
    testl %ecx,%ecx
    jz invalid
    cmpl $127,%ecx
    ja invalid
    movl 8(%ebp),%esi
    movl $pathbuf,%edi
    cld
1:  lodsb
    testb %al,%al
    jz invalid
    movb %al,(%edi)
    incl %edi
    decl %ecx
    jnz 1b
    movb $0,(%edi)
    movw %bx,%ax
    xorw %cx,%cx
    movw $pathbuf,%dx
    int $0x21
    jmp dos_result
.section .text.dos_read_byte,"ax"
.globl dos_read_byte
dos_read_byte:
    SAVE
    movl 8(%ebp),%ebx
    movw $readbuf,%dx
    movw $1,%cx
    movw $0x3f00,%ax
    int $0x21
    jc dos_error
    testw %ax,%ax
    jz eof
    movzbl readbuf,%eax
    RESTORE
eof:
    movl $-1,%eax
    RESTORE
.section .text.dos_file_write,"ax"
.globl dos_file_write
dos_file_write:
    SAVE
    movl 8(%ebp),%ebx
    movl 12(%ebp),%edx
    movl 16(%ebp),%ecx
    testl %ecx,%ecx
    jz zero
    cmpl $65535,%ecx
    ja invalid
    movw $0x4000,%ax
    int $0x21
    jmp dos_result
.section .text.dos_close,"ax"
.globl dos_close
dos_close:
    SAVE
    movl 8(%ebp),%ebx
    movw $0x3e00,%ax
    int $0x21
    jc dos_error
zero:
    xorl %eax,%eax
    RESTORE
dos_result:
    jc dos_error
    movzwl %ax,%eax
    RESTORE
dos_error:
    movzwl %ax,%eax
    negl %eax
    subl $1,%eax
    RESTORE
invalid:
    movl $-65537,%eax
    RESTORE
.section .text.dos_palette,"ax"
.globl dos_palette
dos_palette:
    movl 4(%esp),%eax
    cmpl $255,%eax
    ja 1f
    movw $0x3c8,%dx
    outb %al,%dx
    incw %dx
    movl 8(%esp),%eax
    andb $63,%al
    outb %al,%dx
    movl 12(%esp),%eax
    andb $63,%al
    outb %al,%dx
    movl 16(%esp),%eax
    andb $63,%al
    outb %al,%dx
1:  retl

.section .rodata.empty,"a"
.balign 64
.globl __blood_buf_empty
__blood_buf_empty: .space 8,0
