//! ofPixels.h: `ofPixels_<T>`, a block of pixels in memory, for the three
//! channel types oF uses. A texture is pixels on the GPU; these are the
//! ones the CPU can read and write.
//!
//! ```zig
//! var pix: of.Pixels = .init();
//! defer pix.deinit();
//! if (!of.loadImage(&pix, "photo.png", .{})) return error.NoPhoto;
//!
//! pix.setColor(10, 20, of.Color.red);
//! for (pix.getData()) |*channel| channel.* = 255 - channel.*;
//! tex.loadPixels(&pix);            // needs the window; nothing above does
//! ```
//!
//! As with `Color`, the three types are one generator, `PixelsType`:
//!
//! | type | channel | color |
//! |---|---|---|
//! | `Pixels` | `u8` | `Color` |
//! | `ShortPixels` | `u16` | `ShortColor` |
//! | `FloatPixels` | `f32` | `FloatColor` |
//!
//! Sizes and positions are `usize`, since oF's are `size_t`. A position is
//! not checked against the size, here or in oF.
//!
//! Not bound: oF's line and pixel iterators, which a slice of `getData`
//! replaces, `getPlane`, `getChannel` and `setChannel`, and the conversions
//! between the three types.
const std = @import("std");
const cpp = @import("cpp_bindgen");
const Signature = cpp.Signature;
const Ref = cpp.Ref;
const color = @import("color.zig");

/// `ofImageType`: how many channels, for the calls that do not care about
/// their order.
pub const ImageType = enum(i16) {
    grayscale = 0,
    /// RGB
    color = 1,
    /// RGBA
    color_alpha = 2,
    undefined = 3,
    pub const cpp_name = "ofImageType";
    pub const cpp_kind: cpp.Kind = .@"enum";
};

/// `ofPixelFormat`: the channels of a pixel, and their order.
pub const PixelFormat = enum(i16) {
    gray = 0,
    gray_alpha = 1,
    rgb = 2,
    bgr = 3,
    rgba = 4,
    bgra = 5,
    rgb565 = 6,
    nv12 = 7,
    nv21 = 8,
    yv12 = 9,
    i420 = 10,
    yuy2 = 11,
    uyvy = 12,
    y = 13,
    u = 14,
    v = 15,
    uv = 16,
    vu = 17,
    unknown = -1,
    native = -2,
    pub const cpp_name = "ofPixelFormat";
    pub const cpp_kind: cpp.Kind = .@"enum";

    /// Whether the chroma is in planes after the luma, at a quarter of its
    /// size: 12 bits a pixel.
    ///
    /// oF 0.12.1 allocates 8 of those 12 bits, so a copy into `Pixels` of
    /// its own runs off the end. Only `setFromExternalPixelsFormat`, which
    /// allocates nothing, can hold one of these; the others assert.
    pub fn isPlanar(format: PixelFormat) bool {
        return switch (format) {
            .nv12, .nv21, .yv12, .i420 => true,
            else => false,
        };
    }
};

/// `ofInterpolationMethod`, for `resize`.
pub const InterpolationMethod = enum(i32) {
    nearest_neighbor = 1,
    /// Not implemented in oF 0.12.1; `resize` and `resizeTo` refuse it.
    bilinear = 2,
    /// Cuts every channel of `ShortPixels` off at 255, an oF bug.
    bicubic = 3,
    pub const cpp_name = "ofInterpolationMethod";
    pub const cpp_kind: cpp.Kind = .@"enum";
};

/// `ofPixels_<CppElem>`, with channels of Zig type `E` and colors of type
/// `ColorT`.
fn PixelsType(comptime E: type, comptime CppElem: type, comptime ColorT: type) type {
    return extern struct {
        /// The pointer to the pixels, the width, height and number of
        /// channel values, two flags, and the format.
        _storage: [40]u8 align(8),

        const Self = @This();
        pub const cpp_template: cpp.Template = .{ .name = "ofPixels_", .args = &.{.{ .type = CppElem }}, .kind = .class };
        pub const cpp_abi: cpp.ClassAbi = .managed_copy;

        pub const ctor_sig: Signature = .{ .name = "*", .this = *Self };
        /// Empty. Nothing points back into the object, so it can be moved.
        pub fn init() Self {
            var p: Self = undefined;
            cpp.bind(ctor_sig)(&p);
            return p;
        }
        pub const copy_ctor_sig: Signature = .{ .name = "*", .this = *Self, .args = &.{Ref(*const Self)} };
        /// A copy of `other` with its own memory.
        pub fn initCopy(other: *const Self) Self {
            var p: Self = undefined;
            cpp.bind(copy_ctor_sig)(&p, other);
            return p;
        }
        pub const dtor_sig: Signature = .{ .name = "~", .this = *Self };
        pub fn deinit(self: *Self) void {
            cpp.bind(dtor_sig)(self);
        }
        pub const assign_sig: Signature = .{ .name = ":=", .this = *Self, .args = &.{Ref(*const Self)}, .ret = Ref(*Self) };
        /// `operator=`: makes this a copy of `other`, reusing the memory if
        /// the size is the same. Does nothing if `other` is not allocated.
        pub fn copyFrom(self: *Self, other: *const Self) void {
            _ = cpp.bind(assign_sig)(self, other);
        }

        // allocation. None of these clears the pixels, and a size of zero
        // or an unknown format changes nothing.

        pub const allocate_channels_sig: Signature = .{ .name = "allocate", .this = *Self, .args = &.{ usize, usize, usize } };
        /// `allocate(w, h, channels)`: gray, gray and alpha, RGB or RGBA
        /// for 1 to 4 `channels`.
        pub fn allocate(self: *Self, width: usize, height: usize, channels: usize) void {
            cpp.bind(allocate_channels_sig)(self, width, height, channels);
        }
        pub const allocate_format_sig: Signature = .{ .name = "allocate", .this = *Self, .args = &.{ usize, usize, PixelFormat } };
        /// `allocate(w, h, pixelFormat)`. Not for a planar format; see
        /// `PixelFormat.isPlanar`.
        pub fn allocateFormat(self: *Self, width: usize, height: usize, format: PixelFormat) void {
            std.debug.assert(!format.isPlanar());
            cpp.bind(allocate_format_sig)(self, width, height, format);
        }
        pub const allocate_type_sig: Signature = .{ .name = "allocate", .this = *Self, .args = &.{ usize, usize, ImageType } };
        pub fn allocateType(self: *Self, width: usize, height: usize, image_type: ImageType) void {
            cpp.bind(allocate_type_sig)(self, width, height, image_type);
        }
        pub const isAllocated_sig: Signature = .{ .name = "isAllocated", .this = *const Self, .ret = bool };
        pub fn isAllocated(self: *const Self) bool {
            return cpp.bind(isAllocated_sig)(self);
        }
        pub const clear_sig: Signature = .{ .name = "clear", .this = *Self };
        /// Frees the pixels, leaving this empty and usable again.
        pub fn clear(self: *Self) void {
            cpp.bind(clear_sig)(self);
        }

        // filling from memory. `data` is channel values, row by row from
        // the top, and must hold the whole image.

        pub const setFromPixels_channels_sig: Signature = .{ .name = "setFromPixels", .this = *Self, .args = &.{ [*]const CppElem, usize, usize, usize } };
        /// `setFromPixels(newPixels, w, h, channels)`: a copy of `data`,
        /// with 1 to 4 `channels` as in `allocate`.
        pub fn setFromPixels(self: *Self, data: []const E, width: usize, height: usize, channels: usize) void {
            std.debug.assert(channels >= 1 and channels <= 4);
            std.debug.assert(data.len >= width * height * channels);
            cpp.bind(setFromPixels_channels_sig)(self, @ptrCast(data.ptr), width, height, channels);
        }
        pub const setFromPixels_format_sig: Signature = .{ .name = "setFromPixels", .this = *Self, .args = &.{ [*]const CppElem, usize, usize, PixelFormat } };
        /// The same with the channel order given. Not for a planar format;
        /// see `PixelFormat.isPlanar`.
        pub fn setFromPixelsFormat(self: *Self, data: []const E, width: usize, height: usize, format: PixelFormat) void {
            std.debug.assert(!format.isPlanar());
            assertHolds(data, width, height, format);
            cpp.bind(setFromPixels_format_sig)(self, @ptrCast(data.ptr), width, height, format);
        }
        pub const setFromPixels_type_sig: Signature = .{ .name = "setFromPixels", .this = *Self, .args = &.{ [*]const CppElem, usize, usize, ImageType } };
        pub fn setFromPixelsType(self: *Self, data: []const E, width: usize, height: usize, image_type: ImageType) void {
            assertHolds(data, width, height, switch (image_type) {
                .grayscale => .gray,
                .color => .rgb,
                .color_alpha => .rgba,
                .undefined => .unknown,
            });
            cpp.bind(setFromPixels_type_sig)(self, @ptrCast(data.ptr), width, height, image_type);
        }

        pub const setFromExternalPixels_channels_sig: Signature = .{ .name = "setFromExternalPixels", .this = *Self, .args = &.{ [*]CppElem, usize, usize, usize } };
        /// `setFromExternalPixels(newPixels, w, h, channels)`: uses `data`
        /// itself, with no copy. It must outlive this object or its next
        /// `clear`, which do not free it.
        ///
        /// oF loses track of who owns the memory in `resize` and `rotate90`,
        /// and frees `data`: use `resizeTo` and `rotate90To` instead. Also,
        /// `allocate` and `setFromPixels` at the same size go on using
        /// `data`, and write to it.
        pub fn setFromExternalPixels(self: *Self, data: []E, width: usize, height: usize, channels: usize) void {
            std.debug.assert(channels >= 1 and channels <= 4);
            std.debug.assert(data.len >= width * height * channels);
            cpp.bind(setFromExternalPixels_channels_sig)(self, @ptrCast(data.ptr), width, height, channels);
        }
        pub const setFromExternalPixels_format_sig: Signature = .{ .name = "setFromExternalPixels", .this = *Self, .args = &.{ [*]CppElem, usize, usize, PixelFormat } };
        /// The same with the channel order given.
        pub fn setFromExternalPixelsFormat(self: *Self, data: []E, width: usize, height: usize, format: PixelFormat) void {
            assertHolds(data, width, height, format);
            cpp.bind(setFromExternalPixels_format_sig)(self, @ptrCast(data.ptr), width, height, format);
        }

        pub const setFromAlignedPixels_channels_sig: Signature = .{ .name = "setFromAlignedPixels", .this = *Self, .args = &.{ [*]const CppElem, usize, usize, usize, usize } };
        /// `setFromAlignedPixels(newPixels, w, h, channels, stride)`: a copy
        /// of `data`, whose rows start `stride` **bytes** apart, without the
        /// padding between them.
        pub fn setFromAlignedPixels(self: *Self, data: []const E, width: usize, height: usize, channels: usize, stride: usize) void {
            std.debug.assert(channels >= 1 and channels <= 4);
            assertHoldsRows(data, height, width * channels * @sizeOf(E), stride);
            cpp.bind(setFromAlignedPixels_channels_sig)(self, @ptrCast(data.ptr), width, height, channels, stride);
        }
        pub const setFromAlignedPixels_format_sig: Signature = .{ .name = "setFromAlignedPixels", .this = *Self, .args = &.{ [*]const CppElem, usize, usize, PixelFormat, usize } };
        /// The same with the channel order given. Not for a planar format;
        /// see `PixelFormat.isPlanar`.
        pub fn setFromAlignedPixelsFormat(self: *Self, data: []const E, width: usize, height: usize, format: PixelFormat, stride: usize) void {
            std.debug.assert(!format.isPlanar());
            if (std.debug.runtime_safety) assertHoldsRows(data, height, bytesFromPixelFormat(width, 1, format), stride);
            cpp.bind(setFromAlignedPixels_format_sig)(self, @ptrCast(data.ptr), width, height, format, stride);
        }
        pub const swap_sig: Signature = .{ .name = "swap", .this = *Self, .args = &.{Ref(*Self)} };
        /// Exchanges the two, memory and all, with no copy.
        pub fn swap(self: *Self, other: *Self) void {
            cpp.bind(swap_sig)(self, other);
        }

        pub const bytesFromPixelFormat_sig: Signature = .{ .name = "bytesFromPixelFormat", .class = Self, .args = &.{ usize, usize, PixelFormat }, .ret = usize };
        /// The bytes a `width` by `height` image of `format` takes.
        pub fn bytesFromPixelFormat(width: usize, height: usize, format: PixelFormat) usize {
            return cpp.bind(bytesFromPixelFormat_sig)(width, height, format);
        }
        fn assertHolds(data: []const E, width: usize, height: usize, format: PixelFormat) void {
            if (std.debug.runtime_safety) std.debug.assert(data.len * @sizeOf(E) >= bytesFromPixelFormat(width, height, format));
        }
        fn assertHoldsRows(data: []const E, rows: usize, row_bytes: usize, stride: usize) void {
            std.debug.assert(stride >= row_bytes);
            std.debug.assert(rows == 0 or data.len * @sizeOf(E) >= (rows - 1) * stride + row_bytes);
        }

        // the pixels themselves

        pub const size_sig: Signature = .{ .name = "size", .this = *const Self, .ret = usize };
        pub const getData_sig: Signature = .{ .name = "getData", .this = *Self, .ret = ?[*]CppElem };
        /// Every channel of every pixel, row by row from the top, writable.
        /// Valid until something reallocates the pixels.
        pub fn getData(self: *Self) []E {
            const p: [*]E = @ptrCast(cpp.bind(getData_sig)(self) orelse return &.{});
            return p[0..self.size()];
        }
        pub const getData_const_sig: Signature = .{ .name = "getData", .this = *const Self, .ret = ?[*]const CppElem };
        pub fn getDataConst(self: *const Self) []const E {
            const p: [*]const E = @ptrCast(cpp.bind(getData_const_sig)(self) orelse return &.{});
            return p[0..self.size()];
        }
        /// The number of channel values: width times height times channels.
        pub fn size(self: *const Self) usize {
            return cpp.bind(size_sig)(self);
        }

        pub const getPixelIndex_sig: Signature = .{ .name = "getPixelIndex", .this = *const Self, .args = &.{ usize, usize }, .ret = usize };
        /// Where in `getData` the first channel of the pixel at `(x, y)` is.
        pub fn getPixelIndex(self: *const Self, x: usize, y: usize) usize {
            return cpp.bind(getPixelIndex_sig)(self, x, y);
        }
        pub const getColor_sig: Signature = .{ .name = "getColor", .this = *const Self, .args = &.{ usize, usize }, .ret = ColorT };
        pub fn getColor(self: *const Self, x: usize, y: usize) ColorT {
            return cpp.bind(getColor_sig)(self, x, y);
        }
        pub const getColor_index_sig: Signature = .{ .name = "getColor", .this = *const Self, .args = &.{usize}, .ret = ColorT };
        /// The color of the pixel whose first channel is at `index`, as
        /// `getPixelIndex` gives it.
        pub fn getColorAt(self: *const Self, index: usize) ColorT {
            return cpp.bind(getColor_index_sig)(self, index);
        }
        pub const setColor_sig: Signature = .{ .name = "setColor", .this = *Self, .args = &.{ usize, usize, Ref(*const ColorT) } };
        /// Sets the channels the format has; a gray pixel takes the color's
        /// brightness.
        pub fn setColor(self: *Self, x: usize, y: usize, c: ColorT) void {
            cpp.bind(setColor_sig)(self, x, y, &c);
        }
        pub const setColor_index_sig: Signature = .{ .name = "setColor", .this = *Self, .args = &.{ usize, Ref(*const ColorT) } };
        /// The same at an `index`, as `getPixelIndex` gives it.
        pub fn setColorAt(self: *Self, index: usize, c: ColorT) void {
            cpp.bind(setColor_index_sig)(self, index, &c);
        }
        pub const setColor_all_sig: Signature = .{ .name = "setColor", .this = *Self, .args = &.{Ref(*const ColorT)} };
        /// `setColor(color)`: every pixel.
        pub fn setColorAll(self: *Self, c: ColorT) void {
            cpp.bind(setColor_all_sig)(self, &c);
        }
        pub const set_sig: Signature = .{ .name = "set", .this = *Self, .args = &.{CppElem} };
        /// `set(val)`: every channel of every pixel, alpha included.
        pub fn set(self: *Self, value: E) void {
            cpp.bind(set_sig)(self, elem(value));
        }
        pub const set_channel_sig: Signature = .{ .name = "set", .this = *Self, .args = &.{ usize, CppElem } };
        /// `set(channel, val)`: one channel of every pixel.
        pub fn setChannelValue(self: *Self, channel: usize, value: E) void {
            cpp.bind(set_channel_sig)(self, channel, elem(value));
        }
        fn elem(value: E) CppElem {
            return if (CppElem == cpp.uchar) @fromBackingInt(value) else value;
        }

        // size and format

        pub const getWidth_sig: Signature = .{ .name = "getWidth", .this = *const Self, .ret = usize };
        pub fn getWidth(self: *const Self) usize {
            return cpp.bind(getWidth_sig)(self);
        }
        pub const getHeight_sig: Signature = .{ .name = "getHeight", .this = *const Self, .ret = usize };
        pub fn getHeight(self: *const Self) usize {
            return cpp.bind(getHeight_sig)(self);
        }
        pub const getNumChannels_sig: Signature = .{ .name = "getNumChannels", .this = *const Self, .ret = usize };
        pub fn getNumChannels(self: *const Self) usize {
            return cpp.bind(getNumChannels_sig)(self);
        }
        pub const getNumPlanes_sig: Signature = .{ .name = "getNumPlanes", .this = *const Self, .ret = usize };
        pub fn getNumPlanes(self: *const Self) usize {
            return cpp.bind(getNumPlanes_sig)(self);
        }
        pub const getBytesPerPixel_sig: Signature = .{ .name = "getBytesPerPixel", .this = *const Self, .ret = usize };
        pub fn getBytesPerPixel(self: *const Self) usize {
            return cpp.bind(getBytesPerPixel_sig)(self);
        }
        pub const getBitsPerPixel_sig: Signature = .{ .name = "getBitsPerPixel", .this = *const Self, .ret = usize };
        pub fn getBitsPerPixel(self: *const Self) usize {
            return cpp.bind(getBitsPerPixel_sig)(self);
        }
        pub const getBytesPerChannel_sig: Signature = .{ .name = "getBytesPerChannel", .this = *const Self, .ret = usize };
        pub fn getBytesPerChannel(self: *const Self) usize {
            return cpp.bind(getBytesPerChannel_sig)(self);
        }
        pub const getBitsPerChannel_sig: Signature = .{ .name = "getBitsPerChannel", .this = *const Self, .ret = usize };
        pub fn getBitsPerChannel(self: *const Self) usize {
            return cpp.bind(getBitsPerChannel_sig)(self);
        }
        pub const getBytesStride_sig: Signature = .{ .name = "getBytesStride", .this = *const Self, .ret = usize };
        /// The bytes in a row.
        pub fn getBytesStride(self: *const Self) usize {
            return cpp.bind(getBytesStride_sig)(self);
        }
        pub const getTotalBytes_sig: Signature = .{ .name = "getTotalBytes", .this = *const Self, .ret = usize };
        pub fn getTotalBytes(self: *const Self) usize {
            return cpp.bind(getTotalBytes_sig)(self);
        }
        pub const getPixelFormat_sig: Signature = .{ .name = "getPixelFormat", .this = *const Self, .ret = PixelFormat };
        pub fn getPixelFormat(self: *const Self) PixelFormat {
            return cpp.bind(getPixelFormat_sig)(self);
        }
        pub const getImageType_sig: Signature = .{ .name = "getImageType", .this = *const Self, .ret = ImageType };
        pub fn getImageType(self: *const Self) ImageType {
            return cpp.bind(getImageType_sig)(self);
        }
        pub const setImageType_sig: Signature = .{ .name = "setImageType", .this = *Self, .args = &.{ImageType} };
        /// Converts the pixels: gray is repeated into the color channels, a
        /// new alpha is opaque, and to gray keeps the first channel only.
        pub fn setImageType(self: *Self, image_type: ImageType) void {
            cpp.bind(setImageType_sig)(self, image_type);
        }
        pub const setNumChannels_sig: Signature = .{ .name = "setNumChannels", .this = *Self, .args = &.{usize} };
        /// `setImageType` for 1, 3 or 4 `channels`.
        pub fn setNumChannels(self: *Self, channels: usize) void {
            std.debug.assert(channels == 1 or channels == 3 or channels == 4);
            cpp.bind(setNumChannels_sig)(self, channels);
        }
        pub const swapRgb_sig: Signature = .{ .name = "swapRgb", .this = *Self };
        /// Exchanges the red and blue channels, and RGB for BGR in the
        /// format to match.
        pub fn swapRgb(self: *Self) void {
            cpp.bind(swapRgb_sig)(self);
        }

        // editing. The `...To` forms write to `dst` and leave this as it is.

        pub const crop_sig: Signature = .{ .name = "crop", .this = *Self, .args = &.{ usize, usize, usize, usize } };
        /// Keeps the `width` by `height` area at `(x, y)`, which must lie
        /// inside the image.
        pub fn crop(self: *Self, x: usize, y: usize, width: usize, height: usize) void {
            self.assertInside(x, y, width, height);
            cpp.bind(crop_sig)(self, x, y, width, height);
        }
        pub const cropTo_sig: Signature = .{ .name = "cropTo", .this = *const Self, .args = &.{ Ref(*Self), usize, usize, usize, usize } };
        pub fn cropTo(self: *const Self, dst: *Self, x: usize, y: usize, width: usize, height: usize) void {
            self.assertInside(x, y, width, height);
            cpp.bind(cropTo_sig)(self, dst, x, y, width, height);
        }
        fn assertInside(self: *const Self, x: usize, y: usize, width: usize, height: usize) void {
            if (std.debug.runtime_safety) std.debug.assert(x + width <= self.getWidth() and y + height <= self.getHeight());
        }
        pub const rotate90_sig: Signature = .{ .name = "rotate90", .this = *Self, .args = &.{i32} };
        /// Quarter turns clockwise; negative is counterclockwise.
        pub fn rotate90(self: *Self, clockwise_turns: i32) void {
            cpp.bind(rotate90_sig)(self, clockwise_turns);
        }
        pub const rotate90To_sig: Signature = .{ .name = "rotate90To", .this = *const Self, .args = &.{ Ref(*Self), i32 } };
        pub fn rotate90To(self: *const Self, dst: *Self, clockwise_turns: i32) void {
            cpp.bind(rotate90To_sig)(self, dst, clockwise_turns);
        }
        pub const mirror_sig: Signature = .{ .name = "mirror", .this = *Self, .args = &.{ bool, bool } };
        /// `vertically` swaps top and bottom, `horizontally` left and right.
        pub fn mirror(self: *Self, vertically: bool, horizontally: bool) void {
            cpp.bind(mirror_sig)(self, vertically, horizontally);
        }
        pub const mirrorTo_sig: Signature = .{ .name = "mirrorTo", .this = *const Self, .args = &.{ Ref(*Self), bool, bool } };
        /// A copy and then a `mirror`. oF's own `mirrorTo` leaves parts of
        /// `dst` unset: the middle column of an odd width, and the end of
        /// every row of `ShortPixels` and `FloatPixels`.
        pub fn mirrorTo(self: *const Self, dst: *Self, vertically: bool, horizontally: bool) void {
            if (!self.isAllocated()) return;
            dst.copyFrom(self);
            dst.mirror(vertically, horizontally);
        }
        pub const resize_sig: Signature = .{ .name = "resize", .this = *Self, .args = &.{ usize, usize, InterpolationMethod }, .ret = bool };
        /// Scales to `width` by `height`. Reports whether it did: not if a
        /// size is zero, there are no pixels, or `method` is `.bilinear`.
        /// That one oF has not implemented, and would leave the pixels
        /// uninitialized while reporting success.
        pub fn resize(self: *Self, width: usize, height: usize, method: InterpolationMethod) bool {
            if (method == .bilinear) return false;
            return cpp.bind(resize_sig)(self, width, height, method);
        }
        pub const resizeTo_sig: Signature = .{ .name = "resizeTo", .this = *const Self, .args = &.{ Ref(*Self), InterpolationMethod }, .ret = bool };
        /// Scales to the size of `dst`, which must be allocated with as many
        /// bytes per pixel. Reports whether it did, as `resize` does.
        pub fn resizeTo(self: *const Self, dst: *Self, method: InterpolationMethod) bool {
            if (method == .bilinear) return false;
            return cpp.bind(resizeTo_sig)(self, dst, method);
        }
        pub const pasteInto_sig: Signature = .{ .name = "pasteInto", .this = *const Self, .args = &.{ Ref(*Self), usize, usize }, .ret = bool };
        /// Copies this image over `dst` at `(x, y)`. Reports whether it did:
        /// both must be allocated with as many bytes per pixel, and this one
        /// must fit.
        pub fn pasteInto(self: *const Self, dst: *Self, x: usize, y: usize) bool {
            if (E == u8) return cpp.bind(pasteInto_sig)(self, dst, x, y);

            // oF steps a pointer to channels by a number of bytes, which for
            // these types writes past the end of `dst`. The same checks and
            // the same copy, in channels:
            if (!self.isAllocated() or !dst.isAllocated() or self.getBytesPerPixel() != dst.getBytesPerPixel() or
                x + self.getWidth() > dst.getWidth() or y + self.getHeight() > dst.getHeight()) return false;
            const channels = self.getNumChannels();
            const row = self.getWidth() * channels;
            const dst_row = dst.getWidth() * channels;
            const from = self.getDataConst();
            const to = dst.getData();
            for (0..self.getHeight()) |i| @memcpy(to[(y + i) * dst_row + x * channels ..][0..row], from[i * row ..][0..row]);
            return true;
        }
        pub const blendInto_sig: Signature = .{ .name = "blendInto", .this = *const Self, .args = &.{ Ref(*Self), usize, usize }, .ret = bool };
        /// As `pasteInto`, adding this image to what `dst` keeps after its
        /// alpha, as for premultiplied colors. With no alpha, a plain sum.
        pub fn blendInto(self: *const Self, dst: *Self, x: usize, y: usize) bool {
            return cpp.bind(blendInto_sig)(self, dst, x, y);
        }
    };
}

/// `ofPixels`
pub const Pixels = PixelsType(u8, cpp.uchar, color.Color);
/// `ofShortPixels`
pub const ShortPixels = PixelsType(u16, u16, color.ShortColor);
/// `ofFloatPixels`
pub const FloatPixels = PixelsType(f32, f32, color.FloatColor);
