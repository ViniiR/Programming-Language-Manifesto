const std = @import("std");

pub const KeywordsMap = struct {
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
};

pub const TokenKind = enum {
    Identifier,

    StringLiteral,
    IntLiteral,
    FloatLiteral,

    LParen,
    RParen,
    LCurlyBrace,
    RCurlyBrace,
    LSquareBracket,
    RSquareBracket,

    Comma,
    Period,
    Colon,
    Semicolon,
    Exclamation,

    Ampersand,
    Pipe,
    Caret,
    LessLess,
    GreaterGreater,

    AmpersandEqual,
    PipeEqual,
    CaretEqual,
    LessLessEqual,
    GreaterGreaterEqual,

    Plus,
    Minus,
    Star,
    Slash,
    Percent,
    PlusEqual,
    MinusEqual,
    StarEqual,
    SlashEqual,
    PercentEqual,
    PlusPlus,

    Equal,
    EqualEqual,
    ExclamationEqual,

    Greater,
    GreaterEqual,
    Less,
    LessEqual,

    Hash,
    At,

    // DocComment,

    // Keywords
    True,
    False,
    None,

    Func,
    Return,

    Let,
    Mut,

    If,
    Else,
    And,
    Or,

    For,
    Next,
    Stop,

    // Match,
    // When,

    Export,
    Import,
    As,

    Eof,
};
