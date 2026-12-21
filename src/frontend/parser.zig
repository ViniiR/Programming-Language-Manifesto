const std = @import("std");
const lib = @import("../lib/lib.zig");
const Token = @import("./lexer.zig").Token;
const TokenKind = @import("./token.zig").TokenKind;
const expr = @import("./parser_expressions.zig");
const main = @import("../main.zig");

pub const ParserContext = struct {
    filename: []const u8,
    error_handler: *main.ErrorHandler,
};

pub fn generateAst(
    allocator: std.mem.Allocator,
    tokens: []const Token,
    filename: []const u8,
    error_handler: *main.ErrorHandler,
) !void {
    var iterator = lib.SliceIterator(Token).init(tokens);

    const context = ParserContext{
        .filename = filename,
        .error_handler = error_handler,
    };

    const expression = try expr.parseExpr(allocator, &iterator, &context);

    std.debug.print("{f}\n", .{
        std.json.fmt(expression.*, .{ .whitespace = .indent_4 }),
    });
}
