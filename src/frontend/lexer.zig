const std = @import("std");
const lib = @import("../lib/lib.zig");
const main = @import("../main.zig");

const Token = struct {
    kind: TokenKind,
    lexeme: []const u8,
    pos: struct {
        line: u32,
        // Line column where token starts
        col_start: u32,
        // Line column after the final token character
        col_end: u32,
    },

    pub const empty = @This(){
        .kind = .Eof,
        .lexeme = "Eof",
        .pos = .{
            .line = 0,
            .col_start = 0,
            .col_end = 0,
        },
    };
};

pub fn tokenize2(
    allocator: std.mem.Allocator,
    stream: []const u8,
    error_handler: *main.ErrorHandler,
) !void {
    var token_list = std.ArrayList(Token).empty;
    defer token_list.deinit(allocator);

    var iterator = lib.SliceIterator(u8).init(stream);

    var line_state: LineState = .{
        .line = 1,
        .col = 1, // I absolutely did not want it to start at 0
    };
    while (iterator.next()) |char| : (line_state.moveForward(char)) {
        var token = Token.empty;

        // zig fmt: off
        const kind, const lexeme =
        switch (char) {
            ' ', '\n', '\t', '\r' => continue,
            '(' => .{  TokenKind.LParen,           "("  },
            ')' => .{  TokenKind.RParen,           ")"  },
            '{' => .{  TokenKind.LCurlyBrace,      "{"  },
            '}' => .{  TokenKind.RCurlyBrace,      "}"  },
            '[' => .{  TokenKind.LSquareBracket,   "["  },
            ']' => .{  TokenKind.RSquareBracket,   "]"  },
            ',' => .{  TokenKind.Comma,            ","  },
            '.' => .{  TokenKind.Period,           "."  },
            ':' => .{  TokenKind.Colon,            ":"  },
            ';' => .{  TokenKind.Semicolon,        ";"  },

            '!' => if (iterator.peek() orelse '_' == '=')
                   .{  TokenKind.ExclamationEqual, "!=" }
                else
                   .{  TokenKind.Exclamation,      "!"  },

            '=' => if (iterator.peek() orelse '_' == '=')
                   .{  TokenKind.DoubleEqual,      "==" }
                else
                   .{  TokenKind.Equal,            "="  },

            '+' => if (iterator.peek() orelse '_' == '=')
                   .{  TokenKind.PlusEqual,        "+=" }
                else
                   .{  TokenKind.Plus,             "+"  },

            '-' => if (iterator.peek() orelse '_' == '=')
                   .{  TokenKind.MinusEqual,       "-=" }
                else
                   .{  TokenKind.Minus,            "-"  },

            '*' => if (iterator.peek() orelse '_' == '=')
                   .{  TokenKind.StarEqual,        "*=" }
                else
                   .{  TokenKind.Star,             "*"  },

            '/' => if (iterator.peek() orelse '_' == '=')
                   .{  TokenKind.SlashEqual,       "/=" }
                else if (iterator.peek() orelse '_' == '/')
                    { ignoreComment(&iterator); continue; }
                    // TODO: assert has identical behavior
                    // while (iterator.peek() orelse '_' != '\n') {
                    //     _ = iterator.next();
                    //     continue;
                    // }
                    // else {
                    //     _ = iterator.next();
                    //     continue;
                    // }
                else
                   .{  TokenKind.Slash,            "/"  },

            '%' => if (iterator.peek() orelse '_' == '=')
                   .{  TokenKind.PercentEqual,     "%=" }
                else
                   .{  TokenKind.Percent,          "%"  },

            '>' => if (iterator.peek() orelse '_' == '>')
                   .{  TokenKind.DoubleMore,       ">>" }
                else if (iterator.peek() orelse '_' == '=')
                   .{  TokenKind.MoreEqual,        ">=" }
                else
                   .{  TokenKind.More,             ">"  },

            '<' => if (iterator.peek() orelse '_' == '<')
                   .{  TokenKind.DoubleLess,       "<<" }
                else if (iterator.peek() orelse '_' == '=')
                   .{  TokenKind.LessEqual,        "<=" }
                else
                   .{  TokenKind.Less,             "<"  },

            '&' => .{  TokenKind.Ampersand,        "&"  },
            '|' => .{  TokenKind.Pipe,             "|"  },
            '^' => .{  TokenKind.Caret,            "^"  },
            '~' => .{  TokenKind.Tilde,            "~"  },

            '@' => .{  TokenKind.At,               "@"  },

            else => breakval: {
                if (
                    char == '#' and
                    line_state.isAbsoluteFirst()
                ) {
                    // Special case for shebangs being allowed as
                    // the first 2 characters
                    if (
                        iterator.peek() orelse '_' == '!'
                    ) {
                        ignoreComment(&iterator);
                        continue;
                    }
                    break :breakval .{ TokenKind.Hash, "#" };
                }

                const err = try std.fmt.allocPrint(
                    allocator,
                    "Unknown character: '{s}', at Ln: {any}, Col: {any}", .{
                    &.{char},
                    line_state.line,
                    line_state.col,
                });
                try error_handler.add(allocator,err);
                continue;
            },
        };
        // zig fmt: on

        if (lexeme.len > 1) {
            iterator.skip(lexeme.len - 1);
        }

        token.kind = kind;
        token.lexeme = lexeme;
        token.pos = .{
            .line = line_state.line,
            .col_start = line_state.col,
            .col_end = line_state.col + @as(u32, @intCast(lexeme.len)),
        };
        try token_list.append(allocator, token);
    }
    // Append Eof after parsing tokens
    try token_list.append(allocator, .{
        .kind = .Eof,
        .lexeme = "Eof",
        .pos = .{
            .line = line_state.line,
            .col_start = line_state.col,
            .col_end = line_state.col,
        },
    });

    for (token_list.items) |value| {
        std.debug.print("{any}\n", .{value});
    }
}

const LineState = struct {
    line: u32,
    col: u32,

    const Self = @This();

    pub fn moveLine(self: *Self) void {
        self.line += 1;
        self.col = 1;
    }

    pub fn isAbsoluteFirst(self: *Self) bool {
        return self.line == 1 and self.col == 1;
    }

    fn moveForward(self: *LineState, char: u8) void {
        if (char == '\n') {
            self.moveLine();
        } else {
            self.col += 1;
        }
    }
};

fn ignoreComment(iterator: *lib.SliceIterator(u8)) void {
    while (iterator.peek() orelse '_' != '\n') {
        _ = iterator.next();
        continue;
    }
}

const TokenKind = enum {
    Identifier,

    // TODO:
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
    Tilde,
    DoubleLess,
    DoubleMore,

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

    Equal,
    DoubleEqual,
    ExclamationEqual,

    More,
    MoreEqual,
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

    Const,
    Let,

    If,
    Else,
    And,
    Or,

    For,
    While,
    Cont,
    Break,

    Match,
    When,

    Export,
    Import,

    Eof,
};
