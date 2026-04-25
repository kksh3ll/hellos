const std = @import("std");
const builtin = @import("builtin");
const term = @import("terminal/terminal.zig").terminal;
const serial = @import("drivers/serial.zig");

// 64-bit stack size (matches assembly stack_top)
const STACK_SIZE = 64 * 1024; // 64 KB

export var stack_bytes: [STACK_SIZE]u8 align(16) linksection(".bss") = undefined;

pub extern fn halt() noreturn;

export fn kernel_main() noreturn {
    serial.initialize();
    term.initialize();

    term.write("Hello from Long Mode!");
    term.write("\nWelcome to zig-os in 64-bit mode!\n");
    term.write("GDT and Page Tables initialized.\n");

    serial.writeString("Hello from Long Mode!\r\n");
    serial.writeString("Welcome to zig-os in 64-bit mode!\r\n");
    serial.writeString("GDT and Page Tables initialized.\r\n");

    while (true) {
        term.handleInput();
    }
}
