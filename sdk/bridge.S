.code16gcc
.section .text.start,"ax"
.globl _start
_start:
    movzwl %sp,%esp
    andl $-4,%esp
    pushw %cs
    popw %ds
    pushw %cs
    popw %es
    cld
    cmpl $__stack_floor,%esp
    jb startup_failed
    movl $__bss_start,%edi
    movl $__bss_end,%ecx
    subl %edi,%ecx
    xorl %eax,%eax
    rep stosb
    calll blood_main
    pushl %eax
    calll dos_finish
    popl %eax
    movb $0x4c,%ah
    int $0x21
startup_failed:
    movw $0x4c7d,%ax
    int $0x21

.section .data,"aw"
.align 2
old_irq_off: .word 0
old_irq_seg: .word 0
active: .byte 0
speaker_owned: .byte 0
keys: .byte 0
ext: .byte 0

.section .rodata.capture,"a"
screen_name: .asciz "SCREEN.RAW"
palette_name: .asciz "PALETTE.RAW"

.section .bss.capture,"aw",@nobits
palette: .space 768

.section .text,"ax"
.section .text.dos_start,"ax"
.globl dos_start
dos_start:
    cmpb $0,active
    jne 7f
    pushl %ebx
    pushl %esi
    pushl %edi
    pushl %ebp
    pushw %es
    pushw %ds
    movw $0x0003,%ax
    int $0x10
    movw $0x0013,%ax
    int $0x10
    pushw %cs
    popw %ds
    movw $0x3509,%ax
    int $0x21
    movw %bx,old_irq_off
    movw %es,old_irq_seg
    movb $0,keys
    movb $0,ext
    movw $irq1_handler,%dx
    movw $0x2509,%ax
    int $0x21
    movb $1,active
    popw %ds
    popw %es
    popl %ebp
    popl %edi
    popl %esi
    popl %ebx
7:  retl

.section .text.dos_finish,"ax"
.globl dos_finish
dos_finish:
    pushl %ebx
    pushl %esi
    pushl %edi
    pushl %ebp
    pushw %ds
    pushw %es
    pushw %cs
    popw %ds
    cmpb $0,speaker_owned
    je 6f
    movb $0,speaker_owned
    inb $0x61,%al
    andb $0xfc,%al
    outb %al,$0x61
6:  cmpb $0,active
    je 1f
    movb $0,active
    movw old_irq_off,%dx
    movw old_irq_seg,%ax
    movw %ax,%ds
    movw $0x2509,%ax
    int $0x21
    pushw %cs
    popw %ds
    movw $0x0003,%ax
    int $0x10
1:
    popw %es
    popw %ds
    popl %ebp
    popl %edi
    popl %esi
    popl %ebx
    retl

/* Own IRQ1 only during the game; BIOS handler restored on exit.
   Track make/break events. A/D or arrows, Space, Esc, M, R. */
.code16
irq1_handler:
    pushw %ax
    pushw %bx
    pushw %ds
    pushw %cs
    popw %ds
    inb $0x60,%al
    movb %al,%ah
    cmpb $0xe0,%al
    jne 1f
    movb $1,ext
    jmp 8f
1:
    andb $0x7f,%al
    xorb %bl,%bl
    cmpb $0x4b,%al
    je 2f
    cmpb $0x1e,%al
    je 2f
    cmpb $0x4d,%al
    je 3f
    cmpb $0x20,%al
    je 3f
    cmpb $0x39,%al
    je 4f
    cmpb $0x01,%al
    je 5f
    cmpb $0x32,%al
    je 6f
    cmpb $0x13,%al
    je 7f
    jmp 8f
2:  movb $1,%bl
    jmp 9f
3:  movb $2,%bl
    jmp 9f
4:  movb $4,%bl
    jmp 9f
5:  movb $8,%bl
    jmp 9f
6:  movb $16,%bl
    jmp 9f
7:  movb $32,%bl
9:  testb $0x80,%ah
    jnz 10f
    orb %bl,keys
    jmp 8f
10: notb %bl
    andb %bl,keys
8:
    /* Acknowledge keyboard controller and PIC. */
    movb $0,ext
    inb $0x61,%al
    movb %al,%ah
    orb $0x80,%al
    outb %al,$0x61
    movb %ah,%al
    outb %al,$0x61
    movb $0x20,%al
    outb %al,$0x20
    popw %ds
    popw %bx
    popw %ax
    iretw
.code16gcc

.section .text.dos_keys,"ax"
.globl dos_keys
dos_keys:
    movzbl keys,%eax
    retl

.section .text.dos_frame,"ax"
.globl dos_frame
dos_frame:
    /* Twice per video refresh: ~35 game steps/sec at 70 Hz VGA. */
    movw $0x3da,%dx
    movl $2,%ecx
1:  inb %dx,%al
    testb $8,%al
    jnz 1b
2:  inb %dx,%al
    testb $8,%al
    jz 2b
    decl %ecx
    jnz 1b
    retl

.section .text.dos_rect,"ax"
.globl dos_rect
dos_rect:
    pushl %ebp
    movl %esp,%ebp
    pushl %ebx
    pushl %esi
    pushl %edi
    pushw %es
    /* Restrict every draw to the 320x200 framebuffer. */
    movl 8(%ebp),%eax
    cmpl $320,%eax
    jae 9f
    movl 12(%ebp),%edi
    cmpl $200,%edi
    jae 9f
    movl 16(%ebp),%ebx
    testl %ebx,%ebx
    jz 9f
    movl $320,%ecx
    subl %eax,%ecx
    cmpl %ecx,%ebx
    ja 9f
    movl 20(%ebp),%edx
    testl %edx,%edx
    jz 9f
    movl $200,%ecx
    subl %edi,%ecx
    cmpl %ecx,%edx
    ja 9f
    imull $320,%edi
    addl %eax,%edi
    movw $0xa000,%ax
    movw %ax,%es
    movl $320,%esi
    subl %ebx,%esi
    movl 24(%ebp),%eax
    cld
1:  movl %ebx,%ecx
    rep stosb
    addl %esi,%edi
    decl %edx
    jnz 1b
9:  popw %es
    popl %edi
    popl %esi
    popl %ebx
    popl %ebp
    retl

.section .text.dos_text,"ax"
.globl dos_text
dos_text:
    pushl %ebp
    movl %esp,%ebp
    pushl %ebx
    pushl %esi
    pushl %edi
    pushw %es
    pushw %ds
    /* Reject invalid text coordinates, clip to one 40-column row. */
    cmpl $40,8(%ebp)
    jae 7f
    cmpl $25,12(%ebp)
    jae 7f
    movl 8(%ebp),%edx
    movb 12(%ebp),%dh
    movl 16(%ebp),%ebx
    andl $0xff,%ebx
    movl $40,%ecx
    subl 8(%ebp),%ecx
    cmpl 24(%ebp),%ecx
    jbe 6f
    movl 24(%ebp),%ecx
6:  movl 20(%ebp),%ebp
    pushw %ds
    popw %es
    movw $0x1300,%ax
    int $0x10
7:  popw %ds
    popw %es
    popl %edi
    popl %esi
    popl %ebx
    popl %ebp
    retl

.section .text.dos_tone,"ax"
.globl dos_tone
dos_tone:
    movl 4(%esp),%ecx
    testl %ecx,%ecx
    jz 1f
    cmpl $65535,%ecx
    ja 1f
    movb $1,speaker_owned
    movb $0xb6,%al
    outb %al,$0x43
    movb %cl,%al
    outb %al,$0x42
    movb %ch,%al
    outb %al,$0x42
    inb $0x61,%al
    orb $3,%al
    outb %al,$0x61
    retl
1:  movb $0,speaker_owned
    inb $0x61,%al
    andb $0xfc,%al
    outb %al,$0x61
    retl

.section .text.dos_gate,"ax"
.globl dos_gate
dos_gate:
    inb $0x61,%al
    andb $3,%al
    movzbl %al,%eax
    retl

.section .text.dos_test_mode,"ax"
.globl dos_test_mode
dos_test_mode:
    xorl %eax,%eax
    cmpb $0,0x80
    je 1f
    cmpb $'/',0x82
    jne 1f
    movb 0x83,%al
    andb $0xdf,%al
    cmpb $'T',%al
    je 2f
    cmpb $'K',%al
    jne 3f
    movl $2,%eax
    retl
2:  movl $1,%eax
    retl
3:  xorl %eax,%eax
1:  retl

/* Test-only capture: read actual VGA pixel indices and hardware palette.
   Writes two files in the mounted guest folder. */
.section .text.dos_capture,"ax"
.globl dos_capture
dos_capture:
    pushl %ebp
    pushl %ebx
    pushl %esi
    pushl %edi
    pushw %ds
    pushw %es
    pushw %cs
    popw %ds
    movw $0x3c00,%ax
    xorw %cx,%cx
    movw $screen_name,%dx
    int $0x21
    jc 1f
    movw %ax,%bx
    movw $0xa000,%ax
    movw %ax,%ds
    xorw %dx,%dx
    movw $64000,%cx
    movw $0x4000,%ax
    int $0x21
    movw $0x3e00,%ax
    int $0x21
1:  pushw %cs
    popw %ds
    pushw %cs
    popw %es
    movw $0x3c7,%dx
    xorb %al,%al
    outb %al,%dx
    movw $0x3c9,%dx
    movw $palette,%di
    movw $768,%cx
2:  inb %dx,%al
    stosb
    loop 2b
    movw $0x3c00,%ax
    xorw %cx,%cx
    movw $palette_name,%dx
    int $0x21
    jc 3f
    movw %ax,%bx
    movw $palette,%dx
    movw $768,%cx
    movw $0x4000,%ax
    int $0x21
    movw $0x3e00,%ax
    int $0x21
3:  popw %es
    popw %ds
    popl %edi
    popl %esi
    popl %ebx
    popl %ebp
    retl

.section .text.dos_write,"ax"
.globl dos_write
dos_write:
    pushl %ebx
    pushl %esi
    pushl %edi
    pushl %ebp
    movl 20(%esp),%edx
    movl 24(%esp),%ecx
    movw $1,%bx
    movb $0x40,%ah
    int $0x21
    jc dos_write_fail
    cmpw 24(%esp),%ax
    jne dos_write_fail
    popl %ebp
    popl %edi
    popl %esi
    popl %ebx
    retl

.section .text.__blood_trap_assertion_failed_id,"ax"
.globl __blood_trap_assertion_failed_id
__blood_trap_assertion_failed_id:
    calll dos_finish
    movw $0x4c7f,%ax
    int $0x21
    hlt

.section .text.dos_write_fail,"ax"
dos_write_fail:
    calll dos_finish
    movw $0x4c7e,%ax
    int $0x21
    hlt
