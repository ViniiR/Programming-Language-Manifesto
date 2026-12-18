const std = @import("std");
const lib = @import("../lib/lib.zig");
const main = @import("../main.zig");
const TokenKind = @import("./TokenKind.zig").TokenKind;
const LexerState = @import("./LexerState.zig");
const KeywordsMap = @import("./KeywordsMap.zig");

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
    var keywords_map = try KeywordsMap.new(allocator);
    defer keywords_map.deinit();

    var token_list = std.ArrayList(Token).empty;
    defer token_list.deinit(allocator);

    var iterator = lib.SliceIterator(u8).init(stream);

    var lexer_state: LexerState = .{
        .filepath = filepath,
        .line = 1,
        .col = 1, // I absolutely did not want it to start at 0
        .error_handler = error_handler,
    };
    while (iterator.next()) |char| : (lexer_state.moveForward(char)) {
        const first_col = lexer_state.col;

        // zig fmt: off
        const kind, const lexeme, const width: u32 =
        switch (char) {
            ' ', '\n', '\t', '\r' =>                   continue,

            '(' => .{ TokenKind.LParen,              "(" ,  1 },
            ')' => .{ TokenKind.RParen,              ")" ,  1 },
            '{' => .{ TokenKind.LCurlyBrace,         "{" ,  1 },
            '}' => .{ TokenKind.RCurlyBrace,         "}" ,  1 },
            '[' => .{ TokenKind.LSquareBracket,      "[" ,  1 },
            ']' => .{ TokenKind.RSquareBracket,      "]" ,  1 },

            ',' => .{ TokenKind.Comma,               ","  , 1 },
            '.' => .{ TokenKind.Period,              "."  , 1 },
            ':' => .{ TokenKind.Colon,               ":"  , 1 },
            ';' => .{ TokenKind.Semicolon,           ";"  , 1 },

            '!' => if (iterator.nextIs('='))
                   .{ TokenKind.ExclamationEqual,    "!=" , 2 }
                else
                   .{ TokenKind.Exclamation,         "!"  , 1 },

            '=' => if (iterator.nextIs('='))
                   .{ TokenKind.EqualEqual,          "==" , 2 }
                else
                   .{ TokenKind.Equal,               "="  , 1 },

            '+' => if (iterator.nextIs('='))
                   .{ TokenKind.PlusEqual,           "+=" , 2 }
                else if (iterator.nextIs('+'))
                   .{ TokenKind.PlusPlus,            "++" , 2 }
                else
                   .{ TokenKind.Plus,                "+"  , 1 },

            '-' => if (iterator.nextIs('='))
                   .{ TokenKind.MinusEqual,          "-=" , 2 }
                else
                   .{ TokenKind.Minus,               "-"  , 1 },

            '*' => if (iterator.nextIs('='))
                   .{ TokenKind.StarEqual,           "*=" , 2 }
                else
                   .{ TokenKind.Star,                "*"  , 1 },

            '/' => if (iterator.nextIs('='))
                   .{ TokenKind.SlashEqual,          "/=" , 2 }
                else if (iterator.nextIs('/'))
                    { ignoreComment(&iterator); continue;     }
                else
                   .{ TokenKind.Slash,               "/"  , 1 },

            '%' => if (iterator.nextIs('='))
                   .{ TokenKind.PercentEqual,        "%=" , 2 }
                else
                   .{ TokenKind.Percent,             "%"  , 1 },

            '>' => if (iterator.nextIs('>'))
                if (iterator.nextBeyondIs('='))
                   .{ TokenKind.GreaterGreaterEqual, ">>=", 3 }
                else
                   .{ TokenKind.GreaterGreater,      ">>" , 2 }
                else if (iterator.nextIs('='))
                   .{ TokenKind.GreaterEqual,        ">=" , 2 }
                else
                   .{ TokenKind.Greater,             ">"  , 1 },

            '<' => if (iterator.nextIs('<'))
                if (iterator.nextBeyondIs('='))
                   .{ TokenKind.LessLessEqual,       "<<=", 3 }
                else
                   .{ TokenKind.LessLess,            "<<" , 2 }
                else if (iterator.nextIs('='))
                   .{ TokenKind.LessEqual,           "<=" , 2 }
                else
                   .{ TokenKind.Less,                "<"  , 1 },

            '&' => if (iterator.nextIs('='))
                   .{ TokenKind.AmpersandEqual,      "&=" , 2 }
                else
                   .{ TokenKind.Ampersand,           "&"  , 1 },
            '|' => if (iterator.nextIs('='))
                   .{ TokenKind.PipeEqual,           "|=" , 2 }
                else
                   .{ TokenKind.CaretEqual,          "^=" , 2 },
            '^' => if (iterator.nextIs('='))
                   .{ TokenKind.Caret,               "|=" , 2 }
                else
                   .{ TokenKind.CaretEqual,          "^"  , 1 },
            '@' => .{ TokenKind.At,                  "@"  , 1 },

            '"' => try parseString(
                allocator,
                &iterator,
                &lexer_state,
            ),

            '0'...'9' => try parseNumber(
                allocator,
                &iterator,
                char,
                &lexer_state,
            ),

            '_', 'a'...'z', 'A'...'Z' => try parseIdentifier(
                allocator,
                &iterator,
                char,
                &lexer_state,
                &keywords_map,
            ),

            else => breakval: {
                if (char == '#') {
                    // Special case for shebangs being allowed as
                    // the first 2 characters
                    if (
                        lexer_state.isAbsoluteFirst() and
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
                errdefer allocator.free(err);
                try error_handler.add(
                    allocator,
                    err,
                    lexer_state.line,
                    lexer_state.col,
                    filepath,
                );
                continue;
            },
        };
        // zig fmt: on

        out: switch (kind) {
            // These tokens all walk by themselves
            .StringLiteral, .IntLiteral, .FloatLiteral, .Identifier => {},
            else => {
                // Keywords in enum is quite extensive
                if (keywords_map.get(lexeme)) |_| {
                    break :out;
                }

                // Tokens that are not complex, e.g. At most 3 chars long and not alphanumerical
                // don't walk by themselves
                walkToken(&iterator, &lexer_state, char, lexeme);
            },
        }

        const token = Token{
            .kind = kind,
            .lexeme = lexeme,
            .pos = .{
                .line = lexer_state.line,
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
            .line = lexer_state.line,
            .col_start = lexer_state.col,
            .col_end = lexer_state.col,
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
    lexer_state: *LexerState,
    char: u8,
    lexeme: []const u8,
) void {
    if (lexeme.len > 1) {
        iterator.skip(lexeme.len - 1);
        for (0..lexeme.len - 1) |_| {
            lexer_state.moveForward(char);
        }
    }
}

// TODO: FIXME: there may be a bug where in an input of "\n""
// the second line string has incorrect positioning
// should this be fixed? it is invalid input
fn parseString(
    allocator: std.mem.Allocator,
    iterator: *lib.SliceIterator(u8),
    lexer_state: *LexerState,
) !@Tuple(&.{ TokenKind, []const u8, u32 }) {
    const ESCAPE_CHAR: u8 = '\\';

    var lexeme = std.ArrayList(u8).empty;
    errdefer lexeme.deinit(allocator);

    var width: u32 = 1;

    // TODO: add interpolation
    lexer_state.moveForward('"');
    while (iterator.next()) |current| {
        var char = current;
        if (char == '"') {
            break;
        }

        if (char == '\n' or iterator.peek() == null) {
            try lexer_state.error_handler.add(
                allocator,
                "string literal was not terminated in the same line",
                lexer_state.line,
                lexer_state.col,
                lexer_state.filepath,
            );
            break;
        }

        if (char == ESCAPE_CHAR) {
            const nextChar = iterator.next() orelse break;
            lexer_state.moveForward('_'); // if it is \n it moves to next line when should not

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
                    errdefer allocator.free(msg);
                    try lexer_state.error_handler.add(
                        allocator,
                        msg,
                        lexer_state.line,
                        lexer_state.col,
                        lexer_state.filepath,
                    );
                    continue;
                },
            };

            char = escaped_char;
            width += 1;
        }

        try lexeme.append(allocator, char);
        lexer_state.moveForward('_'); // if it is \n it moves to next line when should not
        width += 1;
    }
    width += 1;

    return .{ TokenKind.StringLiteral, lexeme.items, width };
}

// TODO: handle digit separators, do not allow leading or trailing, or repetition, nor one before or after '.'
fn parseNumber(
    allocator: std.mem.Allocator,
    iterator: *lib.SliceIterator(u8),
    first_char: u8,
    lexer_state: *LexerState,
) !@Tuple(&.{ TokenKind, []const u8, u32 }) {
    const DECIMAL_SEPARATOR: u8 = '.';

    var lexeme = std.ArrayList(u8).empty;
    errdefer lexeme.deinit(allocator);
    try lexeme.append(allocator, first_char);

    var width: u32 = 1;

    try iterateDigits(
        allocator,
        iterator,
        &lexeme,
        lexer_state,
        &width,
    );

    var kind: TokenKind = .IntLiteral;
    if (iterator.nextIs(DECIMAL_SEPARATOR) and isNumber(iterator.peekBeyond())) {
        kind = .FloatLiteral;
        const dot = iterator.next().?;
        lexer_state.moveForward(dot);
        try lexeme.append(allocator, dot);
        width += 1;

        try iterateDigits(
            allocator,
            iterator,
            &lexeme,
            lexer_state,
            &width,
        );
    }

    return .{ kind, lexeme.items, width };
}

fn ignoreComment(iterator: *lib.SliceIterator(u8)) void {
    while (!iterator.nextIs('\n')) {
        if (iterator.peek() == null) {
            break;
        }
        _ = iterator.next();
    }
}

fn isNumber(char: ?u8) bool {
    if (char == null) {
        return false;
    }
    return char.? >= '0' and char.? <= '9';
}

fn iterateDigits(
    allocator: std.mem.Allocator,
    iterator: *lib.SliceIterator(u8),
    lexeme: *std.ArrayList(u8),
    lexer_state: *LexerState,
    width: *u32,
) !void {
    while (iterator.peek()) |char| {
        if (!isNumber(char)) {
            break;
        }
        const it = iterator.next().?;
        try lexeme.append(allocator, it);
        lexer_state.moveForward(it);
        width.* += 1;
    }
}

fn parseIdentifier(
    allocator: std.mem.Allocator,
    iterator: *lib.SliceIterator(u8),
    first_char: u8,
    lexer_state: *LexerState,
    keywords_map: *std.StringHashMap(TokenKind),
) !@Tuple(&.{ TokenKind, []const u8, u32 }) {
    var lexeme = std.ArrayList(u8).empty;
    errdefer lexeme.deinit(allocator);
    try lexeme.append(allocator, first_char);

    while (iterator.peek()) |current| {
        if (!isIdentifierChar(current)) {
            break;
        }

        iterator.skip(1);
        lexer_state.moveForward(current);
        try lexeme.append(allocator, current);
    }

    const kind = keywords_map.get(lexeme.items) orelse .Identifier;

    const owned = try lexeme.toOwnedSlice(allocator);

    return .{ kind, owned, @truncate(owned.len) };
}

fn isIdentifierChar(char: ?u8) bool {
    if (char == null) {
        return false;
    }

    const ch = char.?;
    return (ch == '_') or
        (ch >= 'A' and ch <= 'Z') or
        (ch >= 'a' and ch <= 'z') or
        (ch >= '0' and ch <= '9');
}
