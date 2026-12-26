# Lang concept
<!-- possible names: 
    dawn / main.dawn,
    nightfall / main.nfall
-->

A work in progress, statically typed, scripting programming language

## Shebang

If the first two characters in a file are ```#!``` the first line will be ignored, thus allowing a UNIX shebang


## Hello, world!

```
import "std" as std;

export func main(): Void {
    std.io.println("Hello, world!");
}
```


## Comments

Comments mark the start of a single line that will be ignored
```
// Comment example
// Multiline
```

## Functions

Functions can only be defined in the top-level scope of a file, or a type,  
its name must match ```camelCase```, and their parameters are passed by order.  
All types must be explicit
```
// No parameters, no return value
func foo(): Void {
    return;
}

// With parameters, and a return value
func getNumber(round: Bool): Float {
    return if (round) 10.0 else 10.5;
}

// Calling functions
let a = foo();
let b: Float = getNumber(true);
```

Function parameters can have a default value, for that they will be transformed
into named parameters
```
// Named parameters cannot be followed by unnamed ones
func getFoo(str: String, lowercase: Bool = false): Foo {
    // ...
}
// ...
getFoo("YES", lowercase = true);
getFoo("YES"); // uses default
```

Functions are first-class citizens and have a proper type definition:
```
Func(Int): Float
func foo(bar: Int): Float {}
```


## Control Flow

If statements can contain blocks or be used as expressions
```
// Proper statement, does not result in value
if (cond) {
    // ...
} else if (cond2) {
    // ...
} else {
    // ...
}

// Statement with no blocks (expression value is discarded)
if (cond) fun() else foo();

// As expression
let foo: Int = if (cond) 10 else 20;
```

Match statements work similarly to if statements but utilizing jump tables to match branches.  
A comma is mandatory between branches, even with blocks, and optional after an else branch
```
match (foobarbaz) {
    when ("foo") {
        // ...
    },
    when ("bar", "baz") {
        // ...
    },
    else {
        // ...
    },
}

// As expression
let foo = match (value) {
    when (10) 10 + 20,
    else 11,
};
```


## Variables

There are two types of variables, Constant and Mutable variables:

Variables defined in the top level scope cannot be mutable and must be named in UPPERCASE
```
// Implicit type
let foo = 10;

// Mutable with explicit type
let mut foo2: Int = foo;

// Reassignment
foo2 = 20;
```

Uninitialized variables are variables that should get a value later in the code, using them before that is a runtime error
```
// Uninitialized variables with no type a semantic error
let foo; // not allowed!

// Proper way to define a variable that will be assigned later
let year: Int;
// ...
year = 2026;
```


## Loops

TODO: should it have a range syntax, or C style for?
Unlike many languages, there is only one loop keyword, ```for```

```
// Equivalent to many languages' while loops
for (true) {
    // ...
}

// Loop over every collection item
for (list) |item| {
    // ...
}

// Traditional C style for loop
for (let i = 0; i < 10; i += 1) {
    // ...
}

for {
    // Explicit infinite loop
}
```

There are 2 other keywords related to loops: ```next```, and ```stop```
```
for (list) |item| {
    if (item == 1) {
        stop; // Stop the loop's execution
    }
    next; // Goes to the next iteration
}
```

Loops can have labels attached to them, these labels can be referenced by ```stop```, and ```next``` from nested loops
```
for@foo (list) |i| {
    // ...

    for (list2) |j| {
        // ...
        stop@foo;
    }
}
```


## Payload Captures

TODO: for loop unfinished
```if```, ```for```, and ```catch``` have a specialization syntax to capture payloads from Optionals, Ranges or Errors
```
// For loops can capture ranges
for (0..=9) |i| {
    // 'i' is the captured Int for each iteration in the Range
}

// If statements can also capture optionals
if (some_optional) |value| {
    // ...
}

// Catch error from Error union
let foo = mayFail() catch |err| match (err) {
    when (error.OutOfMemory) // ...
    else // ...
};
```


## Primitive Types

<table>
    <tr>
        <th>Type</th>
        <th>Example</th>
        <th>Info</th>
    </tr>
    <tr>
        <td>Int</td>
        <td>10</td>
        <td>Any number from 0-9 optionally separated by underscores _</td>
    </tr>
    <!-- <tr> -->
    <!--     <td>Int64</td> -->
    <!--     <td>10i64</td> -->
    <!--     <td>Same as Int literal but suffixed by i64</td> -->
    <!-- </tr> -->
    <tr>
        <td>Float</td>
        <td>10.0</td>
        <td>Same as Int but with a period decimal separador .</td>
    </tr>
    <!-- <tr> -->
    <!--     <td>Float64</td> -->
    <!--     <td>10.0f64</td> -->
    <!--     <td>Same as Float but suffixed by f64</td> -->
    <!-- </tr> -->
    <tr>
        <td>Bool</td>
        <td>true</td>
        <td>Keywords true or false</td>
    </tr>
    <tr>
        <td>Void</td>
        <td>none</td>
        <td>Keyword none</td>
    </tr>
    <tr>
        <td>Never</td>
        <td></td>
        <td>Represents a branch of a function that never returns</td>
    </tr>
</table>


## Optional Types

<!-- TODO: should optionals exist? -->
Optional types are a special built-in union named ```?``` they can be used as ```?T```,
they can be assigned the ```none``` keyword to represent an empty value,
or any expression of type T


## Error Types

Error types are a special built-in union named ```!``` they can be used as ```!T```,
WIP:
TODO: add error keyword for special error enum
<!-- TODO: maybe errors are a global type you append to -->


<!-- ## Ranges -->
<!---->
<!-- Ranges represent an iterable list of integers -->
<!-- ``` -->
<!-- let range: Range = 0->9; -->
<!-- ``` -->


## Collections

A collection is a dynamic list of a single Type, you can define it with ```[]T```
```
let coll: []Int = [10, 20, 30];

// They can be indexed with .N
let first = coll.0;
```


## Custom Types

Types can be defined with the ```type``` keyword just like a variable assignment, 
their names must match ```PascalCase```


### Aliases

```
type Meters = Float;
```

### Structures

An object with fields of any type and or methods.  
Structure methods can reference itself with the special parameter ```self```
```
type Foo = struct {
    bar: Int,
    baz: String,

    func barBaz(self): String {
        return "${self.bar}${self.baz}";
    }
};
let some: Foo = Foo {
    bar = 10,
    baz = "String",
};

let bar_baz = some.barBaz() == "10String";
```

### Enumerations

```
// Enums
type Enum = enum {
    Yes,
    No,
    Maybe,
};
let foo = Enum.Yes;
```

### Unions

```
// Unions
// Unions are explicitly enumerated
type Union = union enum {
    integer: Int,
    float: Float,
};
let foo = Union {
    float = 10.0,
};
```


## Keywords

<table>
    <tr>
        <th>Keyword</th>
        <th>Explanation</th>
    </tr>
    <tr>
        <td>true</td>
        <td>Boolean literal of 1 variant</td>
    </tr>
    <tr>
        <td>false</td>
        <td>Boolean literal of 0 variant</td>
    </tr>
    <tr>
        <td>none</td>
        <td>Void literal (represents no value)</td>
    </tr>
    <tr>
        <td>and</td>
        <td>Short-circuiting logical AND</td>
    </tr>
    <tr>
        <td>or</td>
        <td>Short-circuiting logical OR</td>
    </tr>
    <tr>
        <th colspan="4">Conditionals</th>
    </tr>
    <tr>
        <td>if</td>
        <td>Conditional statement (When used as an expression it is required to add an else branch)</td>
    </tr>
    <tr>
        <td>else (if)</td>
        <td>Complementary branch of an if statement (can be followed by another if branch, e.g. else if (false) {})</td>
    </tr>
    <tr>
        <td>match</td>
        <td>Branch selection based on condition, requires at least 2 branches</td>
    </tr>
    <tr>
        <td>when</td>
        <td>Branch for a match expression</td>
    </tr>
    <tr>
        <td>else (match)</td>
        <td>Default branch of match if no other branches are matched</td>
    </tr>
    <tr>
        <th colspan="4">Loops</th>
    </tr>
    <tr>
        <td>for</td>
        <td>Iterates for an index, checks condition and increments index</td>
    </tr>
    <tr>
        <td>while</td>
        <td>Repeatedly executes block while condition is true</td>
    </tr>
    <tr>
        <td>next</td>
        <td>Go to the innermost loop's next iteration</td>
    </tr>
    <tr>
        <td>stop</td>
        <td>Stops the innermost loop's execution</td>
    </tr>
    <tr>
        <th colspan="4">Variables</th>
    </tr>
    <tr>
        <td>let</td>
        <td>Binds immutable value to identifier</td>
    </tr>
    <tr>
        <td>mut</td>
        <td>Specifies let binding is mutable</td>
    </tr>
    <tr>
        <th colspan="4">Functions</th>
    </tr>
    <tr>
        <td>func</td>
        <td>Declares and implements function</td>
    </tr>
    <tr>
        <td>return</td>
        <td>Returns an expression from a function matching its return type (if expression is ommited it implicitly returns none)</td>
    </tr>
    <tr>
        <th colspan="4">Types</th>
    </tr>
    <tr>
        <td>type</td>
        <td>Creates a new type</td>
    </tr>
    <tr>
        <td>struct</td>
        <td>Used together with the type keyword to create a new struct type</td>
    </tr>
    <tr>
        <td>enum</td>
        <td>Used together with the type keyword to create a new enum type</td>
    </tr>
    <tr>
        <td>union</td>
        <td>Used together with the type keyword to create a new union type</td>
    </tr>
    <tr>
        <td>as (cast)</td>
        <td>Casts left expression to right type name</td>
    </tr>
    <tr>
        <td>orelse</td>
        <td>Results in the right expression if left expression is an optional with none</td>
    </tr>
    <!-- <tr> -->
    <!--     <td>Try</td> -->
    <!--     <td>try</td> -->
    <!--     <!-- TODO: use try??? -->
    <!--     <td>Unwraps error union or return its error from the function</td> -->
    <!-- </tr> -->
    <tr>
        <td>catch</td>
        <td>Captures error from error union and executes following expression</td>
    </tr>
    <tr>
        <th colspan="4">Modules</th>
    </tr>
    <tr>
        <td>export</td>
        <td>Specifies that a function, type or constant value is exposed to module importer</td>
    </tr>
    <tr>
        <td>import</td>
        <td>Imports all exported members of a file under a local namespace</td>
    </tr>
    <tr>
        <td>as (namespace)</td>
        <td>Specifies name of namespace</td>
    </tr>
</table>


## Operators

<table>
    <tr>
        <th>Name</th>
        <th>Operator</th>
        <th>Explanation</th>
    </tr>
    <tr>
        <td>Negation</td>
        <td>!</td>
        <td>Negates value of boolean</td>
    </tr>
    <tr>
        <td>And</td>
        <td>and</td>
        <td>Logical And</td>
    </tr>
    <tr>
        <td>Or</td>
        <td>or</td>
        <td>Logical Or</td>
    </tr>
    <tr>
        <td>Structural Equality</td>
        <td>==</td>
        <td>Compares expressions by value</td>
    </tr>
    <tr>
        <td>Structural Difference</td>
        <td>!=</td>
        <td>Negation of Structural Equality</td>
    </tr>
    <!-- <tr> -->
    <!--     <td>Physical Equality</td> -->
    <!--     <td>===</td> -->
    <!--     <td>Checks if expressions are the same value in memory</td> -->
    <!-- </tr> -->
    <!-- <tr> -->
    <!--     <td>Physical Difference</td> -->
    <!--     <td>!==</td> -->
    <!--     <td>Negation of Physical Equality</td> -->
    <!-- </tr> -->
    <tr>
        <td>Greater</td>
        <td>&gt;</td>
        <td>Greater than comparison</td>
    </tr>
    <tr>
        <td>Greater-equal</td>
        <td>&gt;=</td>
        <td>Greater or equals than comparison</td>
    </tr>
    <tr>
        <td>Lesser</td>
        <td>&lt;</td>
        <td>Lesser than comparison</td>
    </tr>
    <tr>
        <td>Lesser-equal</td>
        <td>&lt;=</td>
        <td>Lesser or equals than comparison</td>
    </tr>
    <tr>
        <th colspan="4">Math</th>
    </tr>
    <tr>
        <td>Addition</td>
        <td>+</td>
        <td>Addition</td>
    </tr>
    <tr>
        <td>Subtraction</td>
        <td>-</td>
        <td>Subtraction</td>
    </tr>
    <tr>
        <td>Division</td>
        <td>/</td>
        <td>Division</td>
    </tr>
    <tr>
        <td>Multiplier</td>
        <td>*</td>
        <td>Multiplication</td>
    </tr>
    <tr>
        <td>Remainder</td>
        <td>%</td>
        <td>Remainder</td>
    </tr>
    <tr>
        <th colspan="4">Assignment</th>
    </tr>
    <tr>
        <td>Assignment</td>
        <td>=</td>
        <td>Assigns value to an identifier, including struct members</td>
    </tr>
    <tr>
        <td>Assignment Addition</td>
        <td>+=</td>
        <td>Adds value of variable</td>
    </tr>
    <tr>
        <td>Assignment Subtraction</td>
        <td>-=</td>
        <td>Subtracts value of variable</td>
    </tr>
    <tr>
        <td>Assignment Division</td>
        <td>/=</td>
        <td>Divides value of variable</td>
    </tr>
    <tr>
        <td>Assignment Multiplier</td>
        <td>*=</td>
        <td>Multiplies value of variable</td>
    </tr>
    <tr>
        <td>Assignment Remainder</td>
        <td>%=</td>
        <td>Assigns remainder value to variable</td>
    </tr>
    <tr>
        <th colspan="4">Bitwise</th>
    </tr>
    <tr>
        <td>AND</td>
        <td>&</td>
        <td>Bitwise AND</td>
    </tr>
    <tr>
        <td>OR</td>
        <td>|</td>
        <td>Bitwise OR</td>
    </tr>
    <tr>
        <td>XOR</td>
        <td>^</td>
        <td>Bitwise XOR</td>
    </tr>
    <tr>
        <td>NOT (unary)</td>
        <td>^</td>
        <td>Bitwise NOT</td>
    </tr>
    <tr>
        <td>Left Shift</td>
        <td>&lt;&lt;</td>
        <td>Bitwise left shift</td>
    </tr>
    <tr>
        <td>Right Shift</td>
        <td>&gt;&gt;</td>
        <td>Bitwise right shift</td>
    </tr>
    <tr>
        <td>AND assign</td>
        <td>&=</td>
        <td>Bitwise AND assignment</td>
    </tr>
    <tr>
        <td>OR assign</td>
        <td>|=</td>
        <td>Bitwise OR assignment</td>
    </tr>
    <tr>
        <td>XOR assign</td>
        <td>^=</td>
        <td>Bitwise XOR assignment</td>
    </tr>
    <tr>
        <td>Left Shift assign</td>
        <td>&lt;&lt;=</td>
        <td>Bitwise left shift assignment</td>
    </tr>
    <tr>
        <td>Right Shift assign</td>
        <td>&gt;&gt;=</td>
        <td>Bitwise right shift assignment</td>
    </tr>
    <tr>
        <th colspan="4">Optionals</th>
    </tr>
    <tr>
        <td>Orelse</td>
        <td>orelse</td>
        <td>Results in the right expression if left expression is an optional with none</td>
    </tr>
    <!-- <tr> -->
    <!-- TODO: add this or orelse panic() -->
    <!--     <td>Optional Unwrap</td> -->
    <!--     <td>.?</td> -->
    <!--     <td>Gets the T value of an Optional, if it is none a runtime panic occurs</td> -->
    <!-- </tr> -->
    <tr>
        <th colspan="4">Errors</th>
    </tr>
    <tr>
        <td>Try</td>
        <td>.!</td>
        <!-- TODO: use try??? -->
        <td>Unwraps error union or return its error from the function</td>
    </tr>
    <tr>
        <td>Catch</td>
        <td>catch</td>
        <td>Captures error from error union and executes following expression</td>
    </tr>
    <tr>
        <th colspan="4">Other</th>
    </tr>
    <tr>
        <td>Separator (Comma)</td>
        <td>,</td>
        <td>Separates values</td>
    </tr>
    <tr>
        <td>Member Access (Dot)</td>
        <td>.</td>
        <td>Lets you access members of files or types</td>
    </tr>
    <tr>
        <td>Type Specifier (Colon)</td>
        <td>:</td>
        <td>Specifies type of variables, parameters, struct fields, and functions</td>
    </tr>
    <tr>
        <td>Semicolon</td>
        <td>;</td>
        <td>Ends specific statements</td>
    </tr>
</table>


## Strings

Strings can be created with two double quotes as long as they are in the same line
```
let str: String = "Hello, world!";
```

Multiline strings can be created with ```\\```, they will span from the first character after the second backslash
to the end of the line(only including the newline if the next line is also a multiline string);
They are also considered raw strings, any characters in them will be stored as expected, they do not accept
escape characters nor interpolation
```
let str: String = 
    \\Hello,
    \\ World!
;
```


### String Interpolation

Strings can have expressions embedded inside them using the ```${}``` symbol, anything inside the curly braces will be evaluated,  
to use a literal ${} see String Escape Characters


### String Escape Characters

<table>
    <tr>
        <th>Value</th>
        <th>Symbol</th>
    </tr>
    <tr>
        <td>Newline</td>
        <td>\n</td>
    </tr>
    <tr>
        <td>Carriage Return</td>
        <td>\r</td>
    </tr>
    <tr>
        <td>Tab</td>
        <td>\t</td>
    </tr>
    <tr>
        <td>Backslash</td>
        <td>\\</td>
    </tr>
    <tr>
        <td>Double Quote</td>
        <td>\"</td>
    </tr>
    <tr>
        <td>Currency Symbol</td>
        <td>\$</td>
    </tr>
</table>


## Raw Identifiers

Identifiers may contain reserved keywords, to use them you must wrap the identifier with ```#""```
```
let #"break" = true;
println(#"break");
```


## Naming rules

<table>
    <tr>
        <td>Constant values</td>
        <td>A-Z, 0-9, and underscores _, following CONSTANT_CASE</td>
    </tr>
    <tr>
        <td>Regular variables, and fields</td>
        <td>a-z, 0-9, and underscores _, following snake_case</td>
    </tr>
    <tr>
        <td>Functions and methods</td>
        <td>a-z, A-Z, 0-9, where the first character must be lowercase, following camelCase</td>
    </tr>
    <tr>
        <td>Types and enum variants</td>
        <td>a-z, A-Z, 0-9, where the first character must be uppercase and followed by at least one lowercase letter, following PascalCase</td>
    </tr>
    <tr>
        <td>Namespaces</td>
        <td>a-z, 0-9, where ideally only one word should exist, if more than one exists it should simply be appended to it, following lowercase</td>
    </tr>
</table>


## Modules

Files can export functions, types, imports, and constants to the outside, example:
```
export import "./submod" as submod;

export func foo(): void {
    // ...
}
```

It can be imported like the following:
```
import "foomodule" as foomodule;

foomodule.foo();
```

Modules can be structured in either of these two ways:
<pre><code>
- main.
- mod1.
- mod2/
-    mod2.
-    nested.
</code></pre>
