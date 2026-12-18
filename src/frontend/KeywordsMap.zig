const std = @import("std");
const TokenKind = @import("./TokenKind.zig").TokenKind;

pub fn new(allocator: std.mem.Allocator) !std.StringHashMap(TokenKind) {
    var map: std.StringHashMap(TokenKind) = .init(allocator);

    const items: []const @Tuple(&.{ []const u8, TokenKind }) = &.{
        .{ "true", .True },
        .{ "false", .False },
        .{ "none", .None },

        .{ "func", .Func },
        .{ "return", .Return },

        .{ "let", .Let },
        .{ "mut", .Mut },

        .{ "if", .If },
        .{ "else", .Else },
        .{ "and", .And },
        .{ "or", .Or },

        .{ "for", .For },
        .{ "next", .Next },
        .{ "stop", .Stop },

        .{ "export", .Export },
        .{ "import", .Import },
        .{ "as", .As },
    };

    inline for (items) |item| {
        try map.put(item.@"0", item.@"1");
    }

    return map;
}
