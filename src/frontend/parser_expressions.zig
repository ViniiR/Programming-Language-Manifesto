const std = @import("std");
const main = @import("../main.zig");
const lib = @import("../lib/lib.zig");
const Token = @import("./lexer.zig").Token;
const TokenKind = @import("./token.zig").TokenKind;
const ParserContext = @import("./parser.zig").ParserContext;

const Expr = union(enum) {
    binary: struct {
        operator: Token,
        left: *const Expr,
        right: *const Expr,
    },
    unary: struct {
        operator: Token,
        right: *const Expr,
    },
    literal: Token,
    grouping: *const Expr,
};

const ExpressionError = error{UnknownToken};

pub fn parseExpr(
    allocator: std.mem.Allocator,
    iterator: *lib.SliceIterator(Token),
    context: *const ParserContext,
) anyerror!*const Expr {
    return try parseEquality(allocator, iterator, context);
}
fn parseEquality(
    allocator: std.mem.Allocator,
    iterator: *lib.SliceIterator(Token),
    context: *const ParserContext,
) !*const Expr {
    var expr = try parseComparison(allocator, iterator, context);

    while (nextIsAnyOfThen(iterator, &.{ .EqualEqual, .ExclamationEqual })) {
        const ret = try allocator.create(Expr);
        ret.* = .{
            .binary = .{
                .operator = iterator.peekPrevious().?,
                .left = expr,
                .right = try parseComparison(allocator, iterator, context),
            },
        };
        expr = ret;
    }

    return expr;
}
fn parseComparison(
    allocator: std.mem.Allocator,
    iterator: *lib.SliceIterator(Token),
    context: *const ParserContext,
) !*const Expr {
    var expr = try parseTerminal(allocator, iterator, context);

    while (nextIsAnyOfThen(iterator, &.{ .Greater, .GreaterEqual, .Less, .LessEqual })) {
        const ret = try allocator.create(Expr);
        ret.* = .{
            .binary = .{
                .operator = iterator.peekPrevious().?,
                .left = expr,
                .right = try parseTerminal(allocator, iterator, context),
            },
        };
        expr = ret;
    }

    return expr;
}
fn parseTerminal(
    allocator: std.mem.Allocator,
    iterator: *lib.SliceIterator(Token),
    context: *const ParserContext,
) !*const Expr {
    var expr = try parseFactor(allocator, iterator, context);

    while (nextIsAnyOfThen(iterator, &.{ .Minus, .Plus })) {
        const ret = try allocator.create(Expr);
        ret.* = .{
            .binary = .{
                .operator = iterator.peekPrevious().?,
                .left = expr,
                .right = try parseFactor(allocator, iterator, context),
            },
        };
        expr = ret;
    }

    return expr;
}
fn parseFactor(
    allocator: std.mem.Allocator,
    iterator: *lib.SliceIterator(Token),
    context: *const ParserContext,
) !*const Expr {
    var expr = try parseUnary(allocator, iterator, context);

    while (nextIsAnyOfThen(iterator, &.{ .Slash, .Star })) {
        const ret = try allocator.create(Expr);
        ret.* = .{
            .binary = .{
                .operator = iterator.peekPrevious().?,
                .left = expr,
                .right = try parseUnary(allocator, iterator, context),
            },
        };
        expr = ret;
    }

    return expr;
}
fn parseUnary(
    allocator: std.mem.Allocator,
    iterator: *lib.SliceIterator(Token),
    context: *const ParserContext,
) !*const Expr {
    if (nextIsAnyOfThen(iterator, &.{ .Exclamation, .Minus })) {
        const ret = try allocator.create(Expr);
        ret.* = .{
            .unary = .{
                .operator = iterator.peekPrevious().?,
                .right = try parseUnary(allocator, iterator, context),
            },
        };
        return ret;
    }

    return try parsePrimary(allocator, iterator, context);
}
fn parsePrimary(
    allocator: std.mem.Allocator,
    iterator: *lib.SliceIterator(Token),
    context: *const ParserContext,
) !*const Expr {
    var expr = try allocator.create(Expr);
    errdefer allocator.destroy(expr);
    expr.* = .{
        .literal = undefined,
    };

    if (nextIsAnyOfThen(
        iterator,
        &.{ .True, .False, .None, .IntLiteral, .FloatLiteral, .StringLiteral },
    )) {
        expr.literal = iterator.peekPrevious().?;
    } else if (nextIsAnyOfThen(iterator, &.{.LParen})) {
        const nested = try parseExpr(allocator, iterator, context);
        try consumeExpectingOr(allocator, iterator, .RParen, context);
        expr.* = .{
            .grouping = nested,
        };
    } else {
        if (iterator.peek()) |token| {
            try context.error_handler.add(
                allocator,
                try std.fmt.allocPrint(allocator, "unexpected token {s}", .{@tagName(token.kind)}),
                token.pos.line,
                token.pos.col_start,
                context.filename,
            );
        } else {
            const token = iterator.peekPrevious().?;
            try context.error_handler.add(
                allocator,
                try std.fmt.allocPrint(allocator, "unexpected token {s}", .{@tagName(token.kind)}),
                token.pos.line,
                token.pos.col_start,
                context.filename,
            );
        }

        // TODO:
        return error.UnknownToken;
    }

    return expr;
}

fn nextIsAnyOfThen(iterator: *lib.SliceIterator(Token), comptime any: []const TokenKind) bool {
    for (any) |value| {
        if (iterator.peek() == null) {
            continue;
        }

        if (iterator.peek().?.kind == value) {
            iterator.skip(1);
            return true;
        }
    }

    return false;
}

fn consumeExpectingOr(
    allocator: std.mem.Allocator,
    iterator: *lib.SliceIterator(Token),
    comptime kind: TokenKind,
    context: *const ParserContext,
) !void {
    if (iterator.peek()) |token| {
        if (token.kind == kind) {
            iterator.skip(1);
            return;
        }

        try context.error_handler.add(
            allocator,
            try std.fmt.allocPrint(allocator, "expected {s}, found {s}", .{ @tagName(kind), @tagName(token.kind) }),
            token.pos.line,
            token.pos.col_start,
            context.filename,
        );
    }

    // TODO: panic?
    const eof = iterator.peekPrevious().?;
    try context.error_handler.add(
        allocator,
        try std.fmt.allocPrint(allocator, "expected {s}, found {s}", .{ @tagName(kind), @tagName(eof.kind) }),
        eof.pos.line,
        eof.pos.col_start,
        context.filename,
    );
}
