const std = @import("std");
const testing = std.testing;

const BumpAllocator = struct {
    _buffer: [1024]u8 = undefined,
    _offset: usize = 0,
    pub fn Init() BumpAllocator {
        return BumpAllocator{ ._buffer = undefined, ._offset = 0 };
    }

    pub fn alloc(self: *BumpAllocator, size: usize, alignment: usize) ?[]u8 {
        if (self._offset + size > self._buffer.len) {
            return null;
        }
        // round up to the nearest multiple of alignment
        const aligned_offset = (self._offset + alignment - 1) & ~(alignment - 1);
        const slice = self._buffer[self._offset .. aligned_offset + size];
        self._offset += size;
        return slice;
    }

    pub fn reset(self: *BumpAllocator) void {
        self._offset = 0;
    }
};

test "Basic bump allocation works" {
    var allocator = BumpAllocator.Init();
    const bytes = allocator.alloc(32, 8) orelse return error.OutOfMemory;
    const name = "hello";
    std.mem.copyForwards(u8, bytes[0..name.len], name);
    try testing.expect(std.mem.eql(u8, name, "hello"));
}

test "Null is returned for full buffer" {
    var allocator = BumpAllocator.Init();
    const mem = allocator.alloc(1026, 8);
    try testing.expect(mem == null);

    var allocator2 = BumpAllocator.Init();
    const mem2 = allocator2.alloc(1024, 8);
    try testing.expect(mem2 != null);
    const mem3 = allocator2.alloc(1, 8);
    try testing.expect(mem3 == null);
}

test "Resetting allocated memory works" {
    var allocator = BumpAllocator.Init();
    const bytes = allocator.alloc(32, 8) orelse return error.OutOfMemory;
    const name = "hello";
    std.mem.copyForwards(u8, bytes[0..name.len], name);
    try testing.expect(std.mem.startsWith(u8, bytes, "hello"));
    allocator.reset();
    const name2 = "hey";
    std.mem.copyForwards(u8, bytes[0..name2.len], name2);
    // We don't clear the buffer, so the old data is still there.
    try testing.expect(std.mem.startsWith(u8, bytes, "heylo"));
}

test "Allocating structs works" {
    const Foo = struct {
        a: u32,
        b: u64,
    };
    var allocator = BumpAllocator.Init();
    const bytes = allocator.alloc(@sizeOf(Foo), @alignOf(Foo)) orelse return error.OutOfMemory;
    const foo: *Foo = @ptrCast(@alignCast(bytes.ptr));
    foo.* = Foo{ .a = 42, .b = 84 };
    try testing.expect(foo.a == 42);
    try testing.expect(foo.b == 84);
}
