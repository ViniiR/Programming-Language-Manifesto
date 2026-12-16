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
        const kind, const lexeme, const width: u32 =
        switch (char) {
            ' ', '\n', '\t', '\r' =>               continue,

            '(' => .{ TokenKind.LParen,           "(" , 1 },
            ')' => .{ TokenKind.RParen,           ")" , 1 },
            '{' => .{ TokenKind.LCurlyBrace,      "{" , 1 },
            '}' => .{ TokenKind.RCurlyBrace,      "}" , 1 },
            '[' => .{ TokenKind.LSquareBracket,   "[" , 1 },
            ']' => .{ TokenKind.RSquareBracket,   "]" , 1 },

            ',' => .{ TokenKind.Comma,            "," , 1 },
            '.' => .{ TokenKind.Period,           "." , 1 },
            ':' => .{ TokenKind.Colon,            ":" , 1 },
            ';' => .{ TokenKind.Semicolon,        ";" , 1 },

            '!' => if (iterator.nextIs('='))
                   .{ TokenKind.ExclamationEqual, "!=", 2 }
                else
                   .{ TokenKind.Exclamation,      "!" , 1 },

            '=' => if (iterator.nextIs('='))
                   .{ TokenKind.DoubleEqual,      "==", 2 }
                else
                   .{ TokenKind.Equal,            "=" , 1 },

            '+' => if (iterator.nextIs('='))
                   .{ TokenKind.PlusEqual,        "+=", 2 }
                else if (iterator.nextIs('+'))
                   .{ TokenKind.PlusPlus,         "++", 2 }
                else
                   .{ TokenKind.Plus,             "+" , 1 },

            '-' => if (iterator.nextIs('='))
                   .{ TokenKind.MinusEqual,       "-=", 2 }
                else
                   .{ TokenKind.Minus,            "-" , 1 },

            '*' => if (iterator.nextIs('='))
                   .{ TokenKind.StarEqual,        "*=", 2 }
                else
                   .{ TokenKind.Star,             "*" , 1 },

            '/' => if (iterator.nextIs('='))
                   .{ TokenKind.SlashEqual,       "/=", 2 }
                else if (iterator.nextIs('/'))
                    { ignoreComment(&iterator); continue; }
                else
                   .{ TokenKind.Slash,            "/" , 1 },

            '%' => if (iterator.nextIs('='))
                   .{ TokenKind.PercentEqual,     "%=", 2 }
                else
                   .{ TokenKind.Percent,          "%" , 1 },

            '>' => if (iterator.nextIs('>'))
                   .{ TokenKind.GreaterGreater,   ">>", 2 }
                else if (iterator.nextIs('='))
                   .{ TokenKind.GreaterEqual,     ">=", 2 }
                else
                   .{ TokenKind.Greater,          ">" , 1 },

            '<' => if (iterator.nextIs('<'))
                   .{ TokenKind.LessLess,         "<<", 2 }
                else if (iterator.nextIs('='))
                   .{ TokenKind.LessEqual,        "<=", 2 }
                else
                   .{ TokenKind.Less,             "<" , 1 },

            '&' => .{ TokenKind.Ampersand,        "&" , 1 },
            '|' => .{ TokenKind.Pipe,             "|" , 1 },
            '^' => .{ TokenKind.Caret,            "^" , 1 },

            '@' => .{ TokenKind.At,               "@" , 1 },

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
                    break :breakval .{ TokenKind.Hash, "#", 1 };
                }

                const err = try std.fmt.allocPrint(
                    allocator,
                    "unexpected character '{c}'",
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

        switch (kind) {
            // These tokens all walk by themselves
            .StringLiteral, .IntLiteral, .FloatLiteral => {},
            else => {
                // Tokens that are not complex, e.g. At most 3 chars long and not alphanumerical
                // don't walk by themselves
                walkToken(&iterator, &line_state, char, lexeme);
            },
        }

        const token = Token{
            .kind = kind,
            .lexeme = lexeme,
            .pos = .{
                .line = line_state.line,
                .col_start = first_col,
                .col_end = first_col + width,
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
) !@Tuple(&.{ TokenKind, []const u8, u32 }) {
    const ESCAPE_CHAR: u8 = '\\';

    var lexeme = std.ArrayList(u8).empty;
    errdefer lexeme.deinit(allocator);

    var width: u32 = 1;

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
            width += 1;
        }

        try lexeme.append(allocator, char);
        line_state.moveForward('_'); // if it is \n it moves to next line when should not
        width += 1;
    }
    width += 1;

    return .{ TokenKind.StringLiteral, lexeme.items, width };
}

// TODO: handle decimal separators, do not allow leading or trailing, or repetition, nor one before or after '.'
fn parseNumber(
    allocator: std.mem.Allocator,
    iterator: *lib.SliceIterator(u8),
    first_char: u8,
    line_state: *LineState,
) !@Tuple(&.{ TokenKind, []const u8, u32 }) {
    const DECIMAL_SEPARATOR: u8 = '.';

    var lexeme = std.ArrayList(u8).empty;
    errdefer lexeme.deinit(allocator);
    try lexeme.append(allocator, first_char);

    var width: u32 = 1;

    var kind: TokenKind = .IntLiteral;

    while (iterator.peek()) |char| {
        if (!isNumber(char)) {
            break;
        }
        const it = iterator.next().?;
        try lexeme.append(allocator, it);
        line_state.moveForward(it);
        width += 1;
    }

    if (iterator.nextIs(DECIMAL_SEPARATOR) and isNumber(iterator.peekBeyond())) {
        kind = .FloatLiteral;
        const dot = iterator.next().?;
        line_state.moveForward(dot);
        try lexeme.append(allocator, dot);
        width += 1;

        while (iterator.peek()) |char| {
            if (!isNumber(char)) {
                break;
            }
            const it = iterator.next().?;
            try lexeme.append(allocator, it);
            line_state.moveForward(it);
            width += 1;
        }
    }

    return .{ kind, lexeme.items, width };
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
