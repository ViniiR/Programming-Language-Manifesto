const std = @import("std");
const lib = @import("lib/lib.zig");
const lexer = @import("frontend/lexer.zig");

// https://craftinginterpreters.com/scanning.html

pub fn main(init: std.process.Init) !void {
    var arena_gpa = std.heap.ArenaAllocator.init(init.gpa);
    defer arena_gpa.deinit();
    const arena = arena_gpa.allocator();

    const io = init.io;

    var error_handler = ErrorHandler.empty;
    defer error_handler.deinit(arena);

    // TODO: pass it as arg 1
    const sub_path = "main.txt";
    const file = try std.Io.Dir.openFile(
        std.Io.Dir.cwd(),
        io,
        sub_path,
        .{ .mode = .read_only },
    );
    defer file.close(io);

    const file_content = try lib.io.readFile(arena, io, file);
    const token_list = try lexer.tokenize(arena, file_content, sub_path, &error_handler);
    defer arena.free(token_list);

    for (token_list) |value| {
        std.debug.print(
            "{d}:{d}-{d}|{s}: '{s}'\n",
            .{
                value.pos.line,
                value.pos.col_start,
                value.pos.col_end,
                @tagName(value.kind),
                value.lexeme,
            },
        );
    }

    if (error_handler.had_error) {
        error_handler.reportAll();
        return;
    }
}

pub const Error = struct {
    message: []const u8,
    filepath: []const u8,
    line: u32,
    column: u32,
};

pub const ErrorHandler = struct {
    error_list: std.ArrayList(Error),
    had_error: bool,

    const Self = @This();

    pub const empty = Self{
        .error_list = std.ArrayList(Error).empty,
        .had_error = false,
    };

    pub fn add(
        self: *Self,
        allocator: std.mem.Allocator,
        msg: []const u8,
        line: u32,
        column: u32,
        filepath: []const u8,
    ) !void {
        try self.error_list.append(allocator, .{
            .message = msg,
            .filepath = filepath,
            .line = line,
            .column = column,
        });
        self.had_error = true;
    }

    pub fn reportAll(self: *const Self) void {
        for (self.error_list.items) |err| {
            std.debug.print(
                "{s}:{d}:{d}: {s}\n",
                .{ err.filepath, err.line, err.column, err.message },
            );
        }
    }

    pub fn deinit(self: *Self, allocator: std.mem.Allocator) void {
        for (self.error_list.items) |err| {
            allocator.free(err.message);
        }
        self.error_list.deinit(allocator);
    }
};
