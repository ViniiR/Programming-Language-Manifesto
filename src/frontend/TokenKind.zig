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

    Const,
    Let,

    If,
    Else,
    And,
    Or,

    // For,
    // While,
    // Next,
    // Stop,

    // Match,
    // When,

    Export,
    Import,
    As,

    Eof,
};
