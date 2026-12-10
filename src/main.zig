const std = @import("std");
const lib = @import("lib/lib.zig");
const lexer = @import("frontend/lexer.zig");

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const io = init.io;

    // TODO: pass it as arg 1
    const file = try std.Io.Dir.openFile(
        std.Io.Dir.cwd(),
        io,
        "main.txt",
        .{ .mode = .read_only },
    );
    defer file.close(io);

    const file_content = try lib.io.readFile(arena, io, file);
    try lexer.tokenize2(arena,file_content);
}
