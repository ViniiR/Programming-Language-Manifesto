const ErrorHandler = @import("../main.zig").ErrorHandler;

filepath: []const u8,
line: u32,
col: u32,
error_handler: *ErrorHandler,

const Self = @This();

pub fn moveLine(self: *Self) void {
    self.line += 1;
    self.col = 1;
}

pub fn moveForward(self: *Self, char: u8) void {
    if (char == '\n') {
        self.moveLine();
    } else {
        self.col += 1;
    }
}

pub fn isAbsoluteFirst(self: *Self) bool {
    return self.line == 1 and self.col == 1;
}
