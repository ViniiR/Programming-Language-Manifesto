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

pub fn tokenize(
    allocator: std.mem.Allocator,
    stream: []const u8,
    filepath: []const u8,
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
        const first_col = line_state.col;

        // zig fmt: off
        const kind, const lexeme =
        switch (char) {
            ' ', '\n', '\t', '\r' => continue,

            '(' => .{ TokenKind.LParen,           "("  },
            ')' => .{ TokenKind.RParen,           ")"  },
            '{' => .{ TokenKind.LCurlyBrace,      "{"  },
            '}' => .{ TokenKind.RCurlyBrace,      "}"  },
            '[' => .{ TokenKind.LSquareBracket,   "["  },
            ']' => .{ TokenKind.RSquareBracket,   "]"  },

            ',' => .{ TokenKind.Comma,            ","  },
            '.' => .{ TokenKind.Period,           "."  },
            ':' => .{ TokenKind.Colon,            ":"  },
            ';' => .{ TokenKind.Semicolon,        ";"  },

            '!' => if (iterator.nextIs('='))
                   .{ TokenKind.ExclamationEqual, "!=" }
                else
                   .{ TokenKind.Exclamation,      "!"  },

            '=' => if (iterator.nextIs('='))
                   .{ TokenKind.DoubleEqual,      "==" }
                else
                   .{ TokenKind.Equal,            "="  },

            '+' => if (iterator.nextIs('='))
                   .{ TokenKind.PlusEqual,        "+=" }
                else if (iterator.nextIs('+'))
                   .{ TokenKind.PlusPlus,         "++" }
                else
                   .{ TokenKind.Plus,             "+"  },

            '-' => if (iterator.nextIs('='))
                   .{ TokenKind.MinusEqual,       "-=" }
                else
                   .{ TokenKind.Minus,            "-"  },

            '*' => if (iterator.nextIs('='))
                   .{ TokenKind.StarEqual,        "*=" }
                else
                   .{ TokenKind.Star,             "*"  },

            '/' => if (iterator.nextIs('='))
                   .{ TokenKind.SlashEqual,       "/=" }
                else if (iterator.nextIs('/'))
                    { ignoreComment(&iterator); continue; }
                else
                   .{ TokenKind.Slash,            "/"  },

            '%' => if (iterator.nextIs('='))
                   .{ TokenKind.PercentEqual,     "%=" }
                else
                   .{ TokenKind.Percent,          "%"  },

            '>' => if (iterator.nextIs('>'))
                   .{ TokenKind.GreaterGreater,   ">>" }
                else if (iterator.nextIs('='))
                   .{ TokenKind.GreaterEqual,     ">=" }
                else
                   .{ TokenKind.Greater,          ">"  },

            '<' => if (iterator.nextIs('<'))
                   .{ TokenKind.LessLess,         "<<" }
                else if (iterator.nextIs('='))
                   .{ TokenKind.LessEqual,        "<=" }
                else
                   .{ TokenKind.Less,             "<"  },

            '&' => .{ TokenKind.Ampersand,        "&"  },
            '|' => .{ TokenKind.Pipe,             "|"  },
            '^' => .{ TokenKind.Caret,            "^"  },

            '@' => .{ TokenKind.At,               "@"  },

            // TODO: assign bitwise operators

            '"' => try parseString(
                allocator,
                &iterator,
                &line_state,
                filepath,
                error_handler,
            ),

            '0'...'9' => try parseNumber(
                allocator,
                &iterator,
                char,
                &line_state,
            ),

            else => breakval: {
                if (char == '#') {
                    // Special case for shebangs being allowed as
                    // the first 2 characters
                    if (
                        line_state.isAbsoluteFirst() and
                        iterator.nextIs('!')
                    ) {
                        ignoreComment(&iterator);
                        continue;
                    }
                    break :breakval .{ TokenKind.Hash, "#" };
                }

                const err = try std.fmt.allocPrint(
                    allocator,
                    "unknown character '{c}'",
                    .{char},
                );
                try error_handler.add(
                    allocator,
                    err,
                    line_state.line,
                    line_state.col,
                    filepath,
                );
                continue;
            },
        };
        // zig fmt: on

        var token_back_col: u32 = first_col + @as(u32, @truncate(lexeme.len));

        switch (kind) {
            .StringLiteral => {
                // Accounts for stripped double quotes
                token_back_col += 2;
            },
            .IntLiteral, .FloatLiteral => {}, // no op
            else => {
                walkToken(&iterator, &line_state, char, lexeme);
            },
        }

        const token = Token{
            .kind = kind,
            .lexeme = lexeme,
            .pos = .{
                .line = line_state.line,
                .col_start = first_col,
                .col_end = token_back_col,
            },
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
}

fn walkToken(
    iterator: *lib.SliceIterator(u8),
    line_state: *LineState,
    char: u8,
    lexeme: []const u8,
) void {
    if (lexeme.len > 1) {
        iterator.skip(lexeme.len - 1);
        for (0..lexeme.len - 1) |_| {
            line_state.moveForward(char);
        }
    }
}

// TODO: FIXME: there may be a bug where in an input of "\n""
// the second line string has incorrect positioning
// should this be fixed? it is invalid input
fn parseString(
    allocator: std.mem.Allocator,
    iterator: *lib.SliceIterator(u8),
    line_state: *LineState,
    filepath: []const u8,
    error_handler: *main.ErrorHandler,
) !@Tuple(&.{ TokenKind, []const u8 }) {
    const ESCAPE_CHAR: u8 = '\\';

    var lexeme = std.ArrayList(u8).empty;
    errdefer lexeme.deinit(allocator);

    // TODO: add interpolation
    line_state.moveForward('"');
    while (iterator.next()) |current| {
        var char = current;
        if (char == '"') {
            break;
        }

        if (char == '\n' or iterator.peek() == null) {
            try error_handler.add(
                allocator,
                "string literal was not terminated in the same line",
                line_state.line,
                line_state.col,
                filepath,
            );
            break;
        }

        if (char == ESCAPE_CHAR) {
            const nextChar = iterator.next() orelse break;
            line_state.moveForward('_'); // if it is \n it moves to next line when should not

            const escaped_char: u8 = switch (nextChar) {
                'n' => '\n',
                'r' => '\r',
                't' => '\t',
                '\\' => '\\',
                '"' => '"',
                '$' => '$',
                else => {
                    const msg = try std.fmt.allocPrint(
                        allocator,
                        "invalid escape character '{c}'",
                        .{nextChar},
                    );
                    try error_handler.add(
                        allocator,
                        msg,
                        line_state.line,
                        line_state.col,
                        filepath,
                    );
                    continue;
                },
            };

            char = escaped_char;
        }

        try lexeme.append(allocator, char);

        line_state.moveForward('_'); // if it is \n it moves to next line when should not
    }

    return .{ TokenKind.StringLiteral, lexeme.items };
}

// TODO: handle decimal separators, do not allow leading or trailing, or repetition, nor one before or after '.'
fn parseNumber(
    allocator: std.mem.Allocator,
    iterator: *lib.SliceIterator(u8),
    first_char: u8,
    line_state: *LineState,
) !@Tuple(&.{ TokenKind, []const u8 }) {
    const DECIMAL_SEPARATOR: u8 = '.';

    var lexeme = std.ArrayList(u8).empty;
    errdefer lexeme.deinit(allocator);
    try lexeme.append(allocator, first_char);

    var kind: TokenKind = .IntLiteral;

    while (iterator.peek()) |char| {
        if (!isNumber(char)) {
            break;
        }
        const it = iterator.next().?;
        try lexeme.append(allocator, it);
        line_state.moveForward(it);
    }

    if (iterator.nextIs(DECIMAL_SEPARATOR) and isNumber(iterator.peekBeyond())) {
        kind = .FloatLiteral;
        const dot = iterator.next().?;
        line_state.moveForward(dot);
        try lexeme.append(allocator, dot);

        while (iterator.peek()) |char| {
            if (!isNumber(char)) {
                break;
            }
            const it = iterator.next().?;
            try lexeme.append(allocator, it);
            line_state.moveForward(it);
        }
    }

    return .{ kind, lexeme.items };
}

fn isNumber(char: ?u8) bool {
    if (char == null) {
        return false;
    }
    return char.? >= '0' and char.? <= '9';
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
    while (!iterator.nextIs('\n')) {
        _ = iterator.next();
        continue;
    }
}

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
    // TODO:
    // AmpersandEqual,
    // PipeEqual,
    // CaretEqual,
    // LessLessEqual,
    // GreaterGreaterEqual,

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
    DoubleEqual,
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

    Const,
    Let,

    If,
    Else,
    And,
    Or,

    // For,
    // While,
    // Cont,
    // Break,

    // Match,
    // When,

    Export,
    Import,
    As,

    Eof,
};
