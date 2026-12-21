const std = @import("std");

pub const io = @import("io.zig");

pub fn SliceIterator(comptime T: type) type {
    return struct {
        index: usize,

        /// Private
        slice: []const T,

        const Self = @This();

        /// Start new SliceIterator of type T
        pub fn init(data: []const T) Self {
            return .{
                .index = 0,

                .slice = data,
            };
        }

        /// Moves the iterator and returns the new current value
        pub fn next(self: *Self) ?T {
            if (self.index >= self.slice.len) {
                return null;
            }
            const item = self.slice[self.index];

            self.index += 1;
            return item;
        }
        /// Returns previous value if exists, does not modify the iterator
        pub fn peekPrevious(self: *const Self) ?T {
            if (self.index - 1 >= self.slice.len) {
                return null;
            }

            return self.slice[self.index - 1];
        }
        /// Returns next value if exists, does not modify the iterator
        pub fn peek(self: *const Self) ?T {
            if (self.index >= self.slice.len) {
                return null;
            }

            return self.slice[self.index];
        }
        /// Returns value after the next value if exists, does not modify the iterator
        pub fn peekBeyond(self: *const Self) ?T {
            if (self.index + 1 >= self.slice.len) {
                return null;
            }

            return self.slice[self.index + 1];
        }
        // Equivalent to peek but checks if result is same as char, if null returns false
        pub fn nextIs(self: *const Self, char: u8) bool {
            if (self.index >= self.slice.len) {
                return false;
            }

            return self.slice[self.index] == char;
        }
        // Equivalent to nextIs but checks the value after the next value
        pub fn nextBeyondIs(self: *const Self, char: u8) bool {
            if (self.index + 1 >= self.slice.len) {
                return false;
            }

            return self.slice[self.index + 1] == char;
        }
        /// Calling skip(1) is equivalent to next() but returning void
        pub fn skip(self: *Self, count: usize) void {
            const remaining = self.slice.len - self.index;
            const step = @min(count, remaining);

            self.index += step;
        }
    };
}
