const std = @import("std");

// Page size constants
pub const PAGE_SIZE: usize = 4096;
pub const PAGE_ENTRIES: usize = 512;

// Page flags
pub const FLAG_PRESENT: u64 = 1 << 0;
pub const FLAG_WRITABLE: u64 = 1 << 1;
pub const FLAG_USER: u64 = 1 << 2;
pub const FLAG_WRITETHROUGH: u64 = 1 << 3;
pub const FLAG_NOCACHE: u64 = 1 << 4;
pub const FLAG_ACCESSED: u64 = 1 << 5;
pub const FLAG_DIRTY: u64 = 1 << 6;
pub const FLAG_LARGE: u64 = 1 << 7; // For 2MB pages in PDE
pub const FLAG_GLOBAL: u64 = 1 << 8;

// Page table entry type
pub const PageEntry = u64;

// Page tables structure (aligned to page boundaries)
var pml4_table: [PAGE_ENTRIES]PageEntry align(PAGE_SIZE) linksection(".bss") = [_]PageEntry{0} ** PAGE_ENTRIES;
var pdpt_table: [PAGE_ENTRIES]PageEntry align(PAGE_SIZE) linksection(".bss") = [_]PageEntry{0} ** PAGE_ENTRIES;
var pd_table: [PAGE_ENTRIES]PageEntry align(PAGE_SIZE) linksection(".bss") = [_]PageEntry{0} ** PAGE_ENTRIES;

// Identity map the first 2MB using large pages for simplicity
pub fn initialize() void {
    // Clear all tables (already zero-initialized, but be explicit)
    @memset(&pml4_table, 0);
    @memset(&pdpt_table, 0);
    @memset(&pd_table, 0);

    // Set up PML4T entry 0 -> points to PDPT
    pml4_table[0] = @intFromPtr(&pdpt_table) | FLAG_PRESENT | FLAG_WRITABLE | FLAG_USER;

    // Set up PDPT entry 0 -> points to PD
    pdpt_table[0] = @intFromPtr(&pd_table) | FLAG_PRESENT | FLAG_WRITABLE | FLAG_USER;

    // Set up PD entries for 2MB large pages
    // Map first 512 * 2MB = 1GB of physical memory
    var i: usize = 0;
    while (i < PAGE_ENTRIES) : (i += 1) {
        const phys_addr: u64 = @as(u64, i) * 2 * 1024 * 1024; // 2MB per entry
        pd_table[i] = (phys_addr & 0xFFFF_FFE0_0000) | FLAG_PRESENT | FLAG_WRITABLE | FLAG_USER | FLAG_LARGE;
    }

    // CR3 will be loaded by enablePaging() after PAE is set in CR4
}

fn loadCR3() void {
    const pml4t_addr: u64 = @intFromPtr(&pml4_table);
    asm volatile (
        \\ mov %[addr], %%cr3
        :
        : [addr] "r" (pml4t_addr),
        : .{ .memory = true }
    );
}

pub fn enablePaging() void {
    // Step 1: Enable PAE, PSE, MCE, OSFXSR, OSXMMEXCPT in CR4
    var cr4: u64 = undefined;
    asm volatile (
        \\ mov %%cr4, %[val]
        : [val] "=r" (cr4),
    );
    cr4 |= (1 << 5);  // PAE - Physical Address Extension
    cr4 |= (1 << 4);  // PSE - Page Size Extension
    cr4 |= (1 << 6);  // MCE - Machine Check Exception
    cr4 |= (1 << 9);  // OSFXSR - FXSAVE/FXRSTOR
    cr4 |= (1 << 10); // OSXMMEXCPT - Unmasked SSE Exceptions
    asm volatile (
        \\ mov %[val], %%cr4
        :
        : [val] "r" (cr4),
    );

    // Step 2: Load PML4 into CR3 (must come after PAE is set in CR4)
    loadCR3();

    // Step 3: Enable LME and NXE in EFER MSR (0xC0000080)
    var efer: u64 = undefined;
    asm volatile (
        \\ mov $0xC0000080, %%ecx
        \\ rdmsr
        \\ shl $32, %%rdx
        \\ or %%rax, %%rdx
        \\ mov %%rdx, %[val]
        : [val] "=r" (efer),
    );
    efer |= (1 << 8);  // LME - Long Mode Enable
    efer |= (1 << 11); // NXE - No-Execute Enable
    const efer_low: u32 = @truncate(efer);
    const efer_high: u32 = @truncate(efer >> 32);
    asm volatile (
        \\ mov $0xC0000080, %%ecx
        \\ wrmsr
        :
        : [low] "{eax}" (efer_low),
          [high] "{edx}" (efer_high),
    );

    // Step 4: Enable PG (paging) and WP in CR0 (must be last for long mode)
    var cr0: u64 = undefined;
    asm volatile (
        \\ mov %%cr0, %[val]
        : [val] "=r" (cr0),
    );
    cr0 |= (1 << 31); // PG - Paging
    cr0 |= (1 << 16); // WP - Write Protect
    asm volatile (
        \\ mov %[val], %%cr0
        :
        : [val] "r" (cr0),
        : .{ .memory = true }
    );
}

pub fn getPhysicalAddress(virtual_addr: usize) ?usize {
    // Simple identity mapping for now
    return virtual_addr;
}
