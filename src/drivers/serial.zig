const x86 = @import("../drivers/x86/x86.zig");

const PORT: u16 = 0x3F8; // COM1

pub fn initialize() void {
    // Disable all interrupts
    x86.outb(PORT + 1, 0x00);
    // Enable DLAB (set baud rate divisor)
    x86.outb(PORT + 3, 0x80);
    // Set divisor to 3 (38400 baud) lo byte
    x86.outb(PORT + 0, 0x03);
    // hi byte
    x86.outb(PORT + 1, 0x00);
    // 8 bits, no parity, one stop bit
    x86.outb(PORT + 3, 0x03);
    // Enable FIFO, clear them, with 14-byte threshold
    x86.outb(PORT + 2, 0xC7);
    // IRQs enabled, RTS/DSR set
    x86.outb(PORT + 4, 0x0B);
}

fn isTransmitEmpty() bool {
    return (x86.inb(PORT + 5) & 0x20) != 0;
}

pub fn writeByte(byte: u8) void {
    while (!isTransmitEmpty()) {}
    x86.outb(PORT, byte);
}

pub fn writeString(s: []const u8) void {
    for (s) |c| {
        writeByte(c);
    }
}
