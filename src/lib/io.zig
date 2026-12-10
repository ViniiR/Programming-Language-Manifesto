const std = @import("std");

pub fn readFile(allocator: std.mem.Allocator, io: std.Io, file: std.Io.File) ![:0]const u8 {
    const filesize = try file.length(io);

    var buf: [4096]u8 = undefined;
    var file_reader = file.reader(io, &buf);

    const fr_buf = try allocator.alloc(u8, filesize);
    defer allocator.free(fr_buf);

    try file_reader.interface.readSliceAll(fr_buf);

    return allocator.dupeSentinel(u8, fr_buf, 0);
}

pub fn writeFile(allocator: std.mem.Allocator, io: std.Io, file: std.Io.File, content: []const u8) !void {
    const buf = try allocator.alloc(u8, 4096);
    defer allocator.free(buf);
    var file_writer = file.writer(io, buf);

    const interface = &file_writer.interface;

    try interface.writeAll(content);
    try file_writer.flush();
}
