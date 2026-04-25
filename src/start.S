.section .multiboot_start, "ax"
.global _start32
.code32

// Multiboot2 header - must be in first 32KB of file
.section .multiboot, "a"
.align 8
multiboot2_header:
    .long 0xE85250D6              // magic
    .long 0                       // architecture (i386)
    .long multiboot2_end - multiboot2_header  // header_length
    .long -(0xE85250D6 + 0 + (multiboot2_end - multiboot2_header))  // checksum
    // End tag
    .word 0                       // type
    .word 0                       // flags
    .long 8                       // size
multiboot2_end:

// ============================================================
// 32-bit entry point
// ============================================================
.section .multiboot_start, "ax"
_start32:
    cli

    // Set up a basic stack in 32-bit mode
    lea stack_top_32, %esp

    // Check for multiboot2 bootloader
    cmp $0x36D76289, %eax
    jne .halt

    // ---- Initialize Page Tables ----

    // PML4[0] -> pdpt_table
    lea pdpt_table, %eax
    or $(1 << 0 | 1 << 1 | 1 << 2), %eax  // PRESENT | WRITABLE | USER
    mov %eax, pml4_table

    // PDPT[0] -> pd_table
    lea pd_table, %eax
    or $(1 << 0 | 1 << 1 | 1 << 2), %eax
    mov %eax, pdpt_table

    // PD: identity map first 1GB with 2MB large pages
    xor %eax, %eax              // phys_addr = 0
    lea pd_table, %ebx
    mov $512, %ecx              // 512 entries
1:
    mov %eax, (%ebx)
    orl $(1 << 0 | 1 << 1 | 1 << 2 | 1 << 7), (%ebx)  // PRESENT|WRITABLE|USER|LARGE
    add $0x200000, %eax         // next 2MB
    add $8, %ebx                // next PD entry
    loop 1b

    // ---- Enable Long Mode ----

    // 1. Enable PAE in CR4
    mov %cr4, %eax
    or $(1 << 5), %eax
    mov %eax, %cr4

    // 2. Load PML4 table address into CR3
    lea pml4_table, %eax
    mov %eax, %cr3

    // 3. Enable Long Mode in EFER MSR
    mov $0xC0000080, %ecx
    rdmsr
    or $(1 << 8), %eax          // LME
    or $(1 << 11), %eax         // NXE
    wrmsr

    // 4. Enable paging (PG) and Write Protect (WP) in CR0
    mov %cr0, %eax
    or $(1 << 31), %eax         // PG
    or $(1 << 16), %eax         // WP
    mov %eax, %cr0

    // 5. Load 64-bit GDT
    lgdt gdt_ptr_64

    // 6. Far jump to 64-bit code
    ljmp $0x08, $long_mode_start

.halt:
    cli
    hlt
    jmp .halt

// ============================================================
// 64-bit startup
// ============================================================
.code64
long_mode_start:
    // Reload segment registers with data segment
    mov $0x10, %ax
    mov %ax, %ds
    mov %ax, %es
    mov %ax, %fs
    mov %ax, %gs
    mov %ax, %ss

    // Set up 64-bit stack
    lea stack_top(%rip), %rsp

    // Clear RFLAGS
    pushq $0
    popfq

    // Call kernel_main (Zig function)
    call kernel_main

    cli
    hlt
    jmp .

// ============================================================
// 64-bit GDT
// ============================================================
.section .data, "aw"
.align 16
gdt64:
    .quad 0                       // Null descriptor
    .quad 0x00209A0000000000      // Kernel Code: 64-bit, ring 0
    .quad 0x0000920000000000      // Kernel Data: ring 0

gdt_ptr_64:
    .word . - gdt64 - 1
    .quad gdt64

// ============================================================
// Page Tables (identity map first 1GB with 2MB pages)
// ============================================================
.section .bss, "aw", @nobits
.align 4096
pml4_table:
    .skip 4096
pdpt_table:
    .skip 4096
pd_table:
    .skip 4096

// 64-bit stack (used after long mode transition)
.align 16
stack_bottom:
    .skip 65536                  // 64KB stack for 64-bit mode
stack_top:

// 32-bit stack (used during initialization)
.align 16
stack_bottom_32:
    .skip 16384
stack_top_32:

// Export symbols so Zig code can reference them
.global pml4_table, pdpt_table, pd_table
.global gdt64
