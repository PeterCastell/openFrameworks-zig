//! ofTexture.h: an OpenGL texture, and `ofBaseDraws`, the interface every
//! drawable oF object with a size implements.
//!
//! ```zig
//! var tex: of.Texture = undefined;   // a field of the app struct
//! tex.init();                        // in setup; deinit in exit
//! tex.allocate(256, 256, of.texture.gl_rgba);
//!
//! tex.draw(10, 10);                  // in draw: at its own size
//! tex.drawSized(10, 10, 64, 64);     // scaled to a box
//! ```
//!
//! A texture is usually not allocated by hand: `of.loadImage` fills one
//! from a file, `loadPixels` from a `Pixels`, and a model's
//! (`of.assimp.ModelLoader.getTextureForMesh`) or a mesh's
//! (`of.assimp.MeshHelper.getTextureRef`) comes back ready.
//!
//! **oF's textures are `GL_TEXTURE_RECTANGLE`s unless told otherwise**,
//! whose coordinates are in pixels and which have no mipmaps. A shader's
//! `sampler2D`, and anything else that wants coordinates from 0 to 1, needs
//! `of.disableArbTex()` before the texture is allocated or loaded.
//!
//! Not bound: what takes an `ofBufferObject` (`allocateAsBufferTexture`,
//! `copyTo`, one `loadData`), `bindAsImage`, and the two functions that
//! return the quad as a mesh.
const std = @import("std");
const cpp = @import("cpp_bindgen");
const Signature = cpp.Signature;
const Ref = cpp.Ref;
const math = @import("math.zig");
const matrix = @import("matrix.zig");
const pixels = @import("pixels.zig");
const rectangle = @import("rectangle.zig");

const Vec2 = math.Vec2;
const Vec3 = math.Vec3;
const GlmVec2 = math.GlmVec2;
const GlmVec3 = math.GlmVec3;
const Mat4 = matrix.Mat4;
const Pixels = pixels.Pixels;
const ShortPixels = pixels.ShortPixels;
const FloatPixels = pixels.FloatPixels;
const OfRectangle = rectangle.OfRectangle;

/// `GL_RGB`, `GL_RGBA` and the other unsized internal formats oF's own
/// sketches pass to `allocate`. Any `GLint` internal format will do. The
/// first three are also formats of data, for `loadData`.
pub const gl_luminance: u32 = 0x1909;
pub const gl_rgb: u32 = 0x1907;
pub const gl_rgba: u32 = 0x1908;
pub const gl_rgb32f: u32 = 0x8815;
pub const gl_rgba32f: u32 = 0x8814;

/// Filters for `setTextureMinMagFilter`. The last four are for minifying
/// only, and need mipmaps.
pub const gl_nearest: u32 = 0x2600;
pub const gl_linear: u32 = 0x2601;
pub const gl_nearest_mipmap_nearest: u32 = 0x2700;
pub const gl_linear_mipmap_nearest: u32 = 0x2701;
pub const gl_nearest_mipmap_linear: u32 = 0x2702;
pub const gl_linear_mipmap_linear: u32 = 0x2703;

/// Modes for `setTextureWrap`. A rectangle texture takes only the first.
pub const gl_clamp_to_edge: u32 = 0x812F;
pub const gl_repeat: u32 = 0x2901;
pub const gl_mirrored_repeat: u32 = 0x8370;

/// What `TextureData.textureTarget` can be.
pub const gl_texture_2d: u32 = 0x0DE1;
pub const gl_texture_rectangle: u32 = 0x84F5;

// texture coordinate modes. Switches for the whole program; the first pair
// affects only the textures allocated after it.

pub const ofGetUsingArbTex_sig: Signature = .{ .name = "ofGetUsingArbTex", .ret = bool };
/// Whether new textures are `GL_TEXTURE_RECTANGLE`s, as they are at first.
pub fn getUsingArbTex() bool {
    return cpp.bind(ofGetUsingArbTex_sig)();
}
pub const ofEnableArbTex_sig: Signature = .{ .name = "ofEnableArbTex" };
/// Makes new textures `GL_TEXTURE_RECTANGLE`s: coordinates in pixels, no
/// mipmaps, and `sampler2DRect` in a shader.
pub fn enableArbTex() void {
    cpp.bind(ofEnableArbTex_sig)();
}
pub const ofDisableArbTex_sig: Signature = .{ .name = "ofDisableArbTex" };
/// Makes new textures `GL_TEXTURE_2D`s: coordinates from 0 to 1, mipmaps,
/// and `sampler2D` in a shader.
pub fn disableArbTex() void {
    cpp.bind(ofDisableArbTex_sig)();
}
pub const ofGetUsingNormalizedTexCoords_sig: Signature = .{ .name = "ofGetUsingNormalizedTexCoords", .ret = bool };
pub fn getUsingNormalizedTexCoords() bool {
    return cpp.bind(ofGetUsingNormalizedTexCoords_sig)();
}
pub const ofEnableNormalizedTexCoords_sig: Signature = .{ .name = "ofEnableNormalizedTexCoords" };
/// Has `Texture.bind` scale coordinates from 0 to 1 to what the texture
/// wants, whichever kind it is.
pub fn enableNormalizedTexCoords() void {
    cpp.bind(ofEnableNormalizedTexCoords_sig)();
}
pub const ofDisableNormalizedTexCoords_sig: Signature = .{ .name = "ofDisableNormalizedTexCoords" };
pub fn disableNormalizedTexCoords() void {
    cpp.bind(ofDisableNormalizedTexCoords_sig)();
}
pub const ofIsTextureEdgeHackEnabled_sig: Signature = .{ .name = "ofIsTextureEdgeHackEnabled", .ret = bool };
pub fn isTextureEdgeHackEnabled() bool {
    return cpp.bind(ofIsTextureEdgeHackEnabled_sig)();
}
pub const ofEnableTextureEdgeHack_sig: Signature = .{ .name = "ofEnableTextureEdgeHack" };
/// Has `Texture.drawQuad` draw a `GL_TEXTURE_2D` from one pixel inside its
/// edges, which hides a border there but scales the image slightly. On at
/// first.
pub fn enableTextureEdgeHack() void {
    cpp.bind(ofEnableTextureEdgeHack_sig)();
}
pub const ofDisableTextureEdgeHack_sig: Signature = .{ .name = "ofDisableTextureEdgeHack" };
pub fn disableTextureEdgeHack() void {
    cpp.bind(ofDisableTextureEdgeHack_sig)();
}

/// `ofTexCompression`, for `setCompression`.
pub const TexCompression = enum(i32) {
    none = 0,
    srgb = 1,
    arb = 2,
    pub const cpp_name = "ofTexCompression";
    pub const cpp_kind: cpp.Kind = .@"enum";
};

/// `ofTextureData`: the GL texture's id, target, format and size, which
/// `ofTexture` keeps by value. Reach it through `Texture.getTextureData`;
/// there is no constructing or copying one here.
pub const TextureData = extern struct {
    /// The name OpenGL knows the texture by, for your own GL calls.
    textureID: u32,
    /// `gl_texture_2d` or `gl_texture_rectangle`.
    textureTarget: i32,
    glInternalFormat: i32,
    /// The texture coordinates of the bottom right corner.
    tex_t: f32,
    tex_u: f32,
    /// The size allocated, in pixels.
    tex_w: f32,
    tex_h: f32,
    /// The size drawn.
    width: f32,
    height: f32,
    bFlipTexture: bool,
    compressionType: TexCompression,
    bAllocated: bool,
    minFilter: i32,
    magFilter: i32,
    wrapModeHorizontal: i32,
    wrapModeVertical: i32,
    bufferId: u32,
    /// alpha mask, external-id flag, texture matrix and whether it is used,
    /// mipmap flag
    _private: [88]u8 align(8),

    pub const cpp_name = "ofTextureData";
    pub const cpp_kind: cpp.Kind = .class;
    pub const cpp_abi: cpp.ClassAbi = .managed_copy;
};

/// `ofBaseDraws`: something drawn at a position, at its own size or
/// scaled, with an anchor. An abstract class, nothing but a vtable pointer;
/// `Texture` is the one here that implements it.
pub const BaseDraws = extern struct {
    _bases: cpp.BaseSpan(@This()) align(cpp.baseAlign(@This())),

    pub const cpp_name = "ofBaseDraws";
    pub const cpp_kind: cpp.Kind = .class;
    pub const cpp_abi: cpp.ClassAbi = .managed_copy;
    pub const cpp_virtual_dtor = true;

    pub const dtor_sig: Signature = .{ .name = "~", .this = *BaseDraws };
    pub const draw_sig: Signature = .{ .name = "draw", .this = *const BaseDraws, .args = &.{ f32, f32 }, .virtual = true };
    pub const draw_size_sig: Signature = .{ .name = "draw", .this = *const BaseDraws, .args = &.{ f32, f32, f32, f32 }, .pure = true };
    pub const draw_point_sig: Signature = .{ .name = "draw", .this = *const BaseDraws, .args = &.{Ref(*const GlmVec2)}, .virtual = true };
    pub const draw_rect_sig: Signature = .{ .name = "draw", .this = *const BaseDraws, .args = &.{Ref(*const OfRectangle)}, .virtual = true };
    pub const draw_point_size_sig: Signature = .{ .name = "draw", .this = *const BaseDraws, .args = &.{ Ref(*const GlmVec2), f32, f32 }, .virtual = true };
    pub const getHeight_sig: Signature = .{ .name = "getHeight", .this = *const BaseDraws, .ret = f32, .pure = true };
    pub const getWidth_sig: Signature = .{ .name = "getWidth", .this = *const BaseDraws, .ret = f32, .pure = true };
    /// Not `const` in oF, unlike the two getters it calls.
    pub const getSize_sig: Signature = .{ .name = "getSize", .this = *BaseDraws, .ret = GlmVec2, .virtual = true };
    pub const setAnchorPercent_sig: Signature = .{ .name = "setAnchorPercent", .this = *BaseDraws, .args = &.{ f32, f32 }, .virtual = true };
    pub const setAnchorPoint_sig: Signature = .{ .name = "setAnchorPoint", .this = *BaseDraws, .args = &.{ f32, f32 }, .virtual = true };
    pub const resetAnchor_sig: Signature = .{ .name = "resetAnchor", .this = *BaseDraws, .virtual = true };

    /// Every virtual function `ofBaseDraws` declares, in header order.
    pub const cpp_virtuals: []const Signature = &.{
        dtor_sig,
        draw_sig,
        draw_size_sig,
        draw_point_sig,
        draw_rect_sig,
        draw_point_size_sig,
        getHeight_sig,
        getWidth_sig,
        getSize_sig,
        setAnchorPercent_sig,
        setAnchorPoint_sig,
        resetAnchor_sig,
    };

    /// Draws at `(x, y)`, at the object's own size. A virtual call.
    pub fn draw(self: *const BaseDraws, x: f32, y: f32) void {
        cpp.bindVirtual(draw_sig)(self, x, y);
    }
    /// Draws scaled into the `w` by `h` box at `(x, y)`. A virtual call.
    pub fn drawSized(self: *const BaseDraws, x: f32, y: f32, w: f32, h: f32) void {
        cpp.bindVirtual(draw_size_sig)(self, x, y, w, h);
    }
    pub fn getWidth(self: *const BaseDraws) f32 {
        return cpp.bindVirtual(getWidth_sig)(self);
    }
    pub fn getHeight(self: *const BaseDraws) f32 {
        return cpp.bindVirtual(getHeight_sig)(self);
    }
    pub fn getSize(self: *BaseDraws) Vec2 {
        return cpp.bindVirtual(getSize_sig)(self).to();
    }
};

/// `ofTexture`.
///
/// It holds a `TextureData`, the anchor and two flags. The binding gives
/// only the storage, whose size the glue checks; `getTextureData` is the
/// way to the first.
/// The GL texture behind it is shared by reference count between copies:
/// `initCopy` and every texture returned by value are a second handle on
/// the same GL texture, not a copy of its pixels. `deinit` every one.
pub const Texture = extern struct {
    _bases: cpp.BaseSpan(@This()) align(cpp.baseAlign(@This())),
    _storage: [176]u8 align(8),

    pub const cpp_name = "ofTexture";
    pub const cpp_kind: cpp.Kind = .class;
    pub const cpp_abi: cpp.ClassAbi = .managed_copy;
    pub const cpp_bases: []const type = &.{BaseDraws};
    pub const cpp_virtual_dtor = true;

    pub const ctor_sig: Signature = .{ .name = "*", .this = *Texture };
    /// Runs `ofTexture()` on the storage of `self`: no GL texture yet.
    pub fn init(self: *Texture) void {
        cpp.bind(ctor_sig)(self);
    }
    pub const copy_ctor_sig: Signature = .{ .name = "*", .this = *Texture, .args = &.{Ref(*const Texture)} };
    /// `ofTexture(const ofTexture&)`, on the uninitialized storage of
    /// `self`: a second handle on `other`'s GL texture. Takes the place of
    /// `init`.
    pub fn initCopy(self: *Texture, other: *const Texture) void {
        cpp.bind(copy_ctor_sig)(self, other);
    }
    pub const dtor_sig: Signature = .{ .name = "~", .this = *Texture };
    /// Drops this handle; the last one deletes the GL texture.
    pub fn deinit(self: *Texture) void {
        cpp.bind(dtor_sig)(self);
    }

    /// The `ofBaseDraws` interface. `Texture`'s own wrappers cover it, so
    /// this is for code that takes any drawable.
    pub fn baseDraws(self: *Texture) *BaseDraws {
        return cpp.basePtr(BaseDraws, self);
    }

    // allocation. The twelve overloads are all virtual; the GL work needs
    // the window, so call them from `setup` or later.

    const Data = Ref(*const TextureData);
    pub const allocate_data_sig: Signature = .{ .name = "allocate", .this = *Texture, .args = &.{Data}, .virtual = true };
    pub const allocate_data_format_sig: Signature = .{ .name = "allocate", .this = *Texture, .args = &.{ Data, i32, i32 }, .virtual = true };
    pub const allocate_sig: Signature = .{ .name = "allocate", .this = *Texture, .args = &.{ i32, i32, i32 }, .virtual = true };
    pub const allocate_format_sig: Signature = .{ .name = "allocate", .this = *Texture, .args = &.{ i32, i32, i32, i32, i32 }, .virtual = true };
    pub const allocate_arb_sig: Signature = .{ .name = "allocate", .this = *Texture, .args = &.{ i32, i32, i32, bool }, .virtual = true };
    pub const allocate_arb_format_sig: Signature = .{ .name = "allocate", .this = *Texture, .args = &.{ i32, i32, i32, bool, i32, i32 }, .virtual = true };
    pub const allocate_pixels_sig: Signature = .{ .name = "allocate", .this = *Texture, .args = &.{Ref(*const Pixels)}, .virtual = true };
    pub const allocate_pixels_arb_sig: Signature = .{ .name = "allocate", .this = *Texture, .args = &.{ Ref(*const Pixels), bool }, .virtual = true };
    pub const allocate_short_pixels_sig: Signature = .{ .name = "allocate", .this = *Texture, .args = &.{Ref(*const ShortPixels)}, .virtual = true };
    pub const allocate_short_pixels_arb_sig: Signature = .{ .name = "allocate", .this = *Texture, .args = &.{ Ref(*const ShortPixels), bool }, .virtual = true };
    pub const allocate_float_pixels_sig: Signature = .{ .name = "allocate", .this = *Texture, .args = &.{Ref(*const FloatPixels)}, .virtual = true };
    pub const allocate_float_pixels_arb_sig: Signature = .{ .name = "allocate", .this = *Texture, .args = &.{ Ref(*const FloatPixels), bool }, .virtual = true };

    /// `allocate(w, h, glInternalFormat)`: an empty `width` by `height`
    /// texture of `internal_format` (`gl_rgba`, say), rectangular or
    /// power-of-two as oF's texture settings choose. Reallocating frees the
    /// old one.
    pub fn allocate(self: *Texture, width: u32, height: u32, internal_format: u32) void {
        cpp.bindVirtual(allocate_sig)(self, @bitCast(width), @bitCast(height), @bitCast(internal_format));
    }
    /// `allocate(w, h, glInternalFormat, bUseARBExtension)`: as `allocate`,
    /// with `arb` choosing a `GL_TEXTURE_RECTANGLE` (pixel texture
    /// coordinates) over a `GL_TEXTURE_2D` (normalized ones).
    pub fn allocateArb(self: *Texture, width: u32, height: u32, internal_format: u32, arb: bool) void {
        cpp.bindVirtual(allocate_arb_sig)(self, @bitCast(width), @bitCast(height), @bitCast(internal_format), arb);
    }
    /// `allocate(pix)`: a texture of the size and format of `pix`, a pointer
    /// to `Pixels`, `ShortPixels` or `FloatPixels`, holding them.
    pub fn allocatePixels(self: *Texture, pix: anytype) void {
        cpp.bindVirtual(comptime forPixels(@TypeOf(pix), allocate_pixels_sig, allocate_short_pixels_sig, allocate_float_pixels_sig))(self, pix);
    }
    /// `allocate(pix, bUseARBExtension)`: the same, with `arb` as in
    /// `allocateArb`.
    pub fn allocatePixelsArb(self: *Texture, pix: anytype, arb: bool) void {
        cpp.bindVirtual(comptime forPixels(@TypeOf(pix), allocate_pixels_arb_sig, allocate_short_pixels_arb_sig, allocate_float_pixels_arb_sig))(self, pix, arb);
    }
    pub const isAllocated_sig: Signature = .{ .name = "isAllocated", .this = *const Texture, .ret = bool };
    /// Whether there is a GL texture behind this handle.
    pub fn isAllocated(self: *const Texture) bool {
        return cpp.bind(isAllocated_sig)(self);
    }
    pub const clear_sig: Signature = .{ .name = "clear", .this = *Texture };
    /// Drops this handle's GL texture, as `deinit` does, leaving the
    /// texture unallocated and usable again.
    pub fn clear(self: *Texture) void {
        cpp.bind(clear_sig)(self);
    }

    // uploading and reading back. Like the settings after them, these leave
    // no texture bound on the active texture unit.

    pub const loadData_u8_sig: Signature = .{ .name = "loadData", .this = *Texture, .args = &.{ cpp.ConstPtr([*]const cpp.uchar), i32, i32, i32 } };
    pub const loadData_u16_sig: Signature = .{ .name = "loadData", .this = *Texture, .args = &.{ [*]const u16, i32, i32, i32 } };
    pub const loadData_u32_sig: Signature = .{ .name = "loadData", .this = *Texture, .args = &.{ [*]const u32, i32, i32, i32 } };
    pub const loadData_i8_sig: Signature = .{ .name = "loadData", .this = *Texture, .args = &.{ [*]const i8, i32, i32, i32 } };
    pub const loadData_i16_sig: Signature = .{ .name = "loadData", .this = *Texture, .args = &.{ [*]const i16, i32, i32, i32 } };
    pub const loadData_i32_sig: Signature = .{ .name = "loadData", .this = *Texture, .args = &.{ [*]const i32, i32, i32, i32 } };
    pub const loadData_f32_sig: Signature = .{ .name = "loadData", .this = *Texture, .args = &.{ [*]const f32, i32, i32, i32 } };
    /// `loadData(data, w, h, glFormat)`: uploads `data`, the channels of a
    /// `width` by `height` image, row by row from the top. `T` is `u8`,
    /// `u16`, `u32`, `i8`, `i16`, `i32` or `f32`, and `format` says which
    /// channels they are: `gl_rgb`, `gl_rgba`, `gl_luminance`, or any other
    /// GL format.
    ///
    /// The image goes into the texture's corner. One that is larger than the
    /// texture, or a texture not allocated yet, reallocates it; the second
    /// takes `format` as the internal format too.
    pub fn loadData(self: *Texture, comptime T: type, data: []const T, width: u32, height: u32, format: u32) void {
        std.debug.assert(data.len >= @as(usize, width) * height * minChannels(format));
        const w: i32 = @bitCast(width);
        const h: i32 = @bitCast(height);
        const f: i32 = @bitCast(format);
        switch (T) {
            u8 => cpp.bind(loadData_u8_sig)(self, @ptrCast(data.ptr), w, h, f),
            u16 => cpp.bind(loadData_u16_sig)(self, data.ptr, w, h, f),
            u32 => cpp.bind(loadData_u32_sig)(self, data.ptr, w, h, f),
            i8 => cpp.bind(loadData_i8_sig)(self, data.ptr, w, h, f),
            i16 => cpp.bind(loadData_i16_sig)(self, data.ptr, w, h, f),
            i32 => cpp.bind(loadData_i32_sig)(self, data.ptr, w, h, f),
            f32 => cpp.bind(loadData_f32_sig)(self, data.ptr, w, h, f),
            else => @compileError("loadData: " ++ @typeName(T) ++ " is not a channel type; loadDataRaw takes a pointer and a GL type"),
        }
    }
    /// The channels in a pixel of a GL format, or 1 for a format not listed,
    /// which every format has.
    fn minChannels(format: u32) usize {
        return switch (format) {
            gl_rgba, 0x80E1 => 4, // and GL_BGRA
            gl_rgb, 0x80E0 => 3, // and GL_BGR
            0x8227, 0x190A => 2, // GL_RG and GL_LUMINANCE_ALPHA
            else => 1,
        };
    }
    pub const loadData_raw_sig: Signature = .{ .name = "loadData", .this = *Texture, .args = &.{ *const anyopaque, i32, i32, i32, i32 } };
    /// `loadData(data, w, h, glFormat, glType)`: the same for any GL type,
    /// packed ones included. Nothing checks how much `data` holds, and the
    /// rows are aligned as `glPixelStorei` was last told.
    pub fn loadDataRaw(self: *Texture, data: *const anyopaque, width: u32, height: u32, format: u32, gl_type: u32) void {
        cpp.bind(loadData_raw_sig)(self, data, @bitCast(width), @bitCast(height), @bitCast(format), @bitCast(gl_type));
    }

    pub const loadData_pixels_sig: Signature = .{ .name = "loadData", .this = *Texture, .args = &.{Ref(*const Pixels)} };
    pub const loadData_short_pixels_sig: Signature = .{ .name = "loadData", .this = *Texture, .args = &.{Ref(*const ShortPixels)} };
    pub const loadData_float_pixels_sig: Signature = .{ .name = "loadData", .this = *Texture, .args = &.{Ref(*const FloatPixels)} };
    /// `loadData(pix)`: uploads `pix`, a pointer to `Pixels`, `ShortPixels`
    /// or `FloatPixels`. Allocates the texture to match if it is not yet;
    /// after that it is `loadData`.
    pub fn loadPixels(self: *Texture, pix: anytype) void {
        cpp.bind(comptime forPixels(@TypeOf(pix), loadData_pixels_sig, loadData_short_pixels_sig, loadData_float_pixels_sig))(self, pix);
    }
    pub const loadData_pixels_format_sig: Signature = .{ .name = "loadData", .this = *Texture, .args = &.{ Ref(*const Pixels), i32 } };
    pub const loadData_short_pixels_format_sig: Signature = .{ .name = "loadData", .this = *Texture, .args = &.{ Ref(*const ShortPixels), i32 } };
    pub const loadData_float_pixels_format_sig: Signature = .{ .name = "loadData", .this = *Texture, .args = &.{ Ref(*const FloatPixels), i32 } };
    /// `loadData(pix, glFormat)`: the same, reading the channels of `pix` as
    /// `format` instead of its own. They must be as many.
    pub fn loadPixelsFormat(self: *Texture, pix: anytype, format: u32) void {
        cpp.bind(comptime forPixels(@TypeOf(pix), loadData_pixels_format_sig, loadData_short_pixels_format_sig, loadData_float_pixels_format_sig))(self, pix, @bitCast(format));
    }
    /// The one of three signatures that takes `P`, a pointer to pixels.
    fn forPixels(comptime P: type, comptime byte: Signature, comptime short: Signature, comptime float: Signature) Signature {
        return switch (P) {
            *Pixels, *const Pixels => byte,
            *ShortPixels, *const ShortPixels => short,
            *FloatPixels, *const FloatPixels => float,
            else => @compileError(@typeName(P) ++ " is not a pointer to Pixels, ShortPixels or FloatPixels"),
        };
    }

    pub const loadScreenData_sig: Signature = .{ .name = "loadScreenData", .this = *Texture, .args = &.{ i32, i32, i32, i32 } };
    /// `loadScreenData(x, y, w, h)`: copies the `width` by `height` area of
    /// the screen at `(x, y)`, which the texture must be allocated large
    /// enough for. The texture takes that size, and is drawn flipped, since
    /// the screen's rows run the other way.
    ///
    /// Do not `readToPixels` after copying an area smaller than the texture:
    /// oF makes room for the area and reads the whole texture into it.
    pub fn loadScreenData(self: *Texture, x: i32, y: i32, width: u32, height: u32) void {
        cpp.bind(loadScreenData_sig)(self, x, y, @bitCast(width), @bitCast(height));
    }
    pub const readToPixels_sig: Signature = .{ .name = "readToPixels", .this = *const Texture, .args = &.{Ref(*Pixels)} };
    pub const readToPixels_short_sig: Signature = .{ .name = "readToPixels", .this = *const Texture, .args = &.{Ref(*ShortPixels)} };
    pub const readToPixels_float_sig: Signature = .{ .name = "readToPixels", .this = *const Texture, .args = &.{Ref(*FloatPixels)} };
    /// `readToPixels(pixels)`: copies the texture back from the GPU into
    /// `pix`, a `*Pixels`, `*ShortPixels` or `*FloatPixels`, allocating it
    /// to match. Waits for the GPU to finish what it was drawing.
    pub fn readToPixels(self: *const Texture, pix: anytype) void {
        cpp.bind(comptime forPixels(@TypeOf(pix), readToPixels_sig, readToPixels_short_sig, readToPixels_float_sig))(self, pix);
    }

    // sampling. These set the GL texture's own state, so allocate it first.

    pub const setTextureWrap_sig: Signature = .{ .name = "setTextureWrap", .this = *Texture, .args = &.{ i32, i32 } };
    /// What a coordinate past the edge samples, across and down:
    /// `gl_clamp_to_edge`, which it is at first, `gl_repeat` or
    /// `gl_mirrored_repeat`.
    pub fn setTextureWrap(self: *Texture, horizontal: u32, vertical: u32) void {
        cpp.bind(setTextureWrap_sig)(self, @bitCast(horizontal), @bitCast(vertical));
    }
    pub const setTextureMinMagFilter_sig: Signature = .{ .name = "setTextureMinMagFilter", .this = *Texture, .args = &.{ i32, i32 } };
    /// How the texture is sampled when drawn smaller and larger than it is:
    /// `gl_linear`, which both are at first, or `gl_nearest`; `min` can also
    /// be one of the mipmap filters. Until the texture has mipmaps
    /// (`generateMipmap`), one of those changes nothing, `mag` included, and
    /// logs a warning.
    pub fn setTextureMinMagFilter(self: *Texture, min: u32, mag: u32) void {
        cpp.bind(setTextureMinMagFilter_sig)(self, @bitCast(min), @bitCast(mag));
    }
    pub const enableMipmap_sig: Signature = .{ .name = "enableMipmap", .this = *Texture };
    /// Has every upload from now on generate mipmaps, and the next
    /// allocation filter with them. So call this before the texture is
    /// allocated or loaded; for one that already is, `generateMipmap` and
    /// then `setTextureMinMagFilter`. Not for a rectangle texture.
    pub fn enableMipmap(self: *Texture) void {
        cpp.bind(enableMipmap_sig)(self);
    }
    pub const disableMipmap_sig: Signature = .{ .name = "disableMipmap", .this = *Texture };
    pub fn disableMipmap(self: *Texture) void {
        cpp.bind(disableMipmap_sig)(self);
    }
    pub const generateMipmap_sig: Signature = .{ .name = "generateMipmap", .this = *Texture };
    /// Generates the mipmaps of what is in the texture now. It is not
    /// filtered with them until `setTextureMinMagFilter` says so. Logs a
    /// warning for a rectangle texture, which cannot have any.
    pub fn generateMipmap(self: *Texture) void {
        cpp.bind(generateMipmap_sig)(self);
    }
    pub const hasMipmap_sig: Signature = .{ .name = "hasMipmap", .this = *const Texture, .ret = bool };
    pub fn hasMipmap(self: *const Texture) bool {
        return cpp.bind(hasMipmap_sig)(self);
    }
    pub const setCompression_sig: Signature = .{ .name = "setCompression", .this = *Texture, .args = &.{TexCompression} };
    /// Records `compression` in the texture's `TextureData`. Nothing in oF
    /// 0.12.1 reads it.
    pub fn setCompression(self: *Texture, compression: TexCompression) void {
        cpp.bind(setCompression_sig)(self, compression);
    }
    pub const setRGToRGBASwizzles_sig: Signature = .{ .name = "setRGToRGBASwizzles", .this = *Texture, .args = &.{bool} };
    /// Samples a one-channel texture as gray instead of red, and a
    /// two-channel one as gray and alpha. For the sized formats (`GL_R8`,
    /// `GL_RG8` and the rest); others are left alone.
    pub fn setRGToRGBASwizzles(self: *Texture, on: bool) void {
        cpp.bind(setRGToRGBASwizzles_sig)(self, on);
    }
    pub const setSwizzle_sig: Signature = .{ .name = "setSwizzle", .this = *Texture, .args = &.{ u32, u32 } };
    /// `setSwizzle(srcSwizzle, dstChannel)`: samples the channel `swizzle`
    /// names (`GL_TEXTURE_SWIZZLE_R`, say) from `channel` (`GL_ALPHA`, say).
    pub fn setSwizzle(self: *Texture, swizzle: u32, channel: u32) void {
        cpp.bind(setSwizzle_sig)(self, swizzle, channel);
    }

    // the GL texture behind it

    pub const getTextureData_sig: Signature = .{ .name = "getTextureData", .this = *Texture, .ret = Ref(*TextureData) };
    /// The texture's own data, writable. Its `textureID` and
    /// `textureTarget` are what your own GL calls need to use the texture.
    /// Logs an error for a texture that is not allocated.
    pub fn getTextureData(self: *Texture) *TextureData {
        return cpp.bind(getTextureData_sig)(self);
    }
    pub const getTextureData_const_sig: Signature = .{ .name = "getTextureData", .this = *const Texture, .ret = Ref(*const TextureData) };
    pub fn getTextureDataConst(self: *const Texture) *const TextureData {
        return cpp.bind(getTextureData_const_sig)(self);
    }
    pub const setUseExternalTextureID_sig: Signature = .{ .name = "setUseExternalTextureID", .this = *Texture, .args = &.{u32} };
    /// Wraps a GL texture you made, dropping the one there was. Set the
    /// target, size, format and `tex_*` fields of `getTextureData` to match
    /// it. Deleting it stays up to you.
    pub fn setUseExternalTextureID(self: *Texture, id: u32) void {
        cpp.bind(setUseExternalTextureID_sig)(self, id);
    }
    pub const setAlphaMask_sig: Signature = .{ .name = "setAlphaMask", .this = *Texture, .args = &.{Ref(*Texture)} };
    /// Draws this texture through the alpha of `mask`, which must have the
    /// same target. It keeps a handle of its own on the mask's GL texture.
    pub fn setAlphaMask(self: *Texture, mask: *Texture) void {
        cpp.bind(setAlphaMask_sig)(self, mask);
    }
    pub const disableAlphaMask_sig: Signature = .{ .name = "disableAlphaMask", .this = *Texture };
    pub fn disableAlphaMask(self: *Texture) void {
        cpp.bind(disableAlphaMask_sig)(self);
    }
    pub const getAlphaMask_sig: Signature = .{ .name = "getAlphaMask", .this = *const Texture, .ret = ?*const Texture };
    /// This texture's handle on its mask, or null if it has none.
    pub fn getAlphaMask(self: *const Texture) ?*const Texture {
        return cpp.bind(getAlphaMask_sig)(self);
    }
    pub const setTextureMatrix_sig: Signature = .{ .name = "setTextureMatrix", .this = *Texture, .args = &.{Ref(*const Mat4)} };
    /// A transform of the texture coordinates, applied whenever the texture
    /// is bound.
    pub fn setTextureMatrix(self: *Texture, m: Mat4) void {
        cpp.bind(setTextureMatrix_sig)(self, &m);
    }
    pub const getTextureMatrix_sig: Signature = .{ .name = "getTextureMatrix", .this = *const Texture, .ret = Ref(*const Mat4) };
    pub fn getTextureMatrix(self: *const Texture) Mat4 {
        return cpp.bind(getTextureMatrix_sig)(self).*;
    }
    pub const isUsingTextureMatrix_sig: Signature = .{ .name = "isUsingTextureMatrix", .this = *const Texture, .ret = bool };
    pub fn isUsingTextureMatrix(self: *const Texture) bool {
        return cpp.bind(isUsingTextureMatrix_sig)(self);
    }
    pub const disableTextureMatrix_sig: Signature = .{ .name = "disableTextureMatrix", .this = *Texture };
    /// Stops applying the matrix, and resets it to the identity.
    pub fn disableTextureMatrix(self: *Texture) void {
        cpp.bind(disableTextureMatrix_sig)(self);
    }

    // drawing. Each draws a textured quad, anchored as `setAnchor*` says.

    /// `draw(x, y)`, at the texture's own size. Overrides `ofBaseDraws`'s;
    /// the call is virtual.
    pub const draw_sig: Signature = .{ .name = "draw", .this = *const Texture, .args = &.{ f32, f32 }, .virtual = true };
    pub fn draw(self: *const Texture, x: f32, y: f32) void {
        cpp.bindVirtual(draw_sig)(self, x, y);
    }
    pub fn drawv(self: *const Texture, pos: Vec2) void {
        self.draw(pos[0], pos[1]);
    }
    /// `draw(x, y, w, h)`, scaled into the box. Virtual, too.
    pub const draw_size_sig: Signature = .{ .name = "draw", .this = *const Texture, .args = &.{ f32, f32, f32, f32 }, .virtual = true };
    pub fn drawSized(self: *const Texture, x: f32, y: f32, w: f32, h: f32) void {
        cpp.bindVirtual(draw_size_sig)(self, x, y, w, h);
    }
    pub fn drawSizedv(self: *const Texture, pos: Vec2, size: Vec2) void {
        self.drawSized(pos[0], pos[1], size[0], size[1]);
    }
    /// `draw(const glm::vec3&)`: at a point in 3D, at the texture's size.
    pub const draw_pos3_sig: Signature = .{ .name = "draw", .this = *const Texture, .args = &.{Ref(*const GlmVec3)} };
    pub fn draw3(self: *const Texture, pos: Vec3) void {
        cpp.bind(draw_pos3_sig)(self, &GlmVec3.from(pos));
    }
    /// `draw(const glm::vec3&, float w, float h)`.
    pub const draw_pos3_size_sig: Signature = .{ .name = "draw", .this = *const Texture, .args = &.{ Ref(*const GlmVec3), f32, f32 } };
    pub fn drawSized3(self: *const Texture, pos: Vec3, size: Vec2) void {
        cpp.bind(draw_pos3_size_sig)(self, &GlmVec3.from(pos), size[0], size[1]);
    }
    /// `draw(p1, p2, p3, p4)`: onto any quad, its corners in the order
    /// top-left, top-right, bottom-right, bottom-left.
    pub const draw_quad_sig: Signature = .{
        .name = "draw",
        .this = *const Texture,
        .args = &.{ Ref(*const GlmVec3), Ref(*const GlmVec3), Ref(*const GlmVec3), Ref(*const GlmVec3) },
    };
    pub fn drawQuad(self: *const Texture, p1: Vec3, p2: Vec3, p3: Vec3, p4: Vec3) void {
        cpp.bind(draw_quad_sig)(self, &GlmVec3.from(p1), &GlmVec3.from(p2), &GlmVec3.from(p3), &GlmVec3.from(p4));
    }
    /// `drawSubsection(x, y, w, h, sx, sy, sw, sh)`: the `sw` by `sh`
    /// region at `(sx, sy)` of the texture, in its pixels, into the `w` by
    /// `h` box at `(x, y)`.
    pub const drawSubsection_sig: Signature = .{
        .name = "drawSubsection",
        .this = *const Texture,
        .args = &.{ f32, f32, f32, f32, f32, f32, f32, f32 },
    };
    pub fn drawSubsection(self: *const Texture, pos: Vec2, size: Vec2, src_pos: Vec2, src_size: Vec2) void {
        cpp.bind(drawSubsection_sig)(self, pos[0], pos[1], size[0], size[1], src_pos[0], src_pos[1], src_size[0], src_size[1]);
    }

    // binding, for a mesh drawn with its texture coordinates

    /// `bind(textureLocation)`: makes this the texture of texture unit
    /// `unit` for what is drawn until `unbind`. A mesh drawn in between
    /// samples it through its own texture coordinates.
    pub const bind_sig: Signature = .{ .name = "bind", .this = *const Texture, .args = &.{i32} };
    pub fn bind(self: *const Texture, unit: u32) void {
        cpp.bind(bind_sig)(self, @bitCast(unit));
    }
    pub const unbind_sig: Signature = .{ .name = "unbind", .this = *const Texture, .args = &.{i32} };
    pub fn unbind(self: *const Texture, unit: u32) void {
        cpp.bind(unbind_sig)(self, @bitCast(unit));
    }

    // size and anchor

    pub const getWidth_sig: Signature = .{ .name = "getWidth", .this = *const Texture, .ret = f32, .virtual = true };
    pub fn getWidth(self: *const Texture) f32 {
        return cpp.bindVirtual(getWidth_sig)(self);
    }
    pub const getHeight_sig: Signature = .{ .name = "getHeight", .this = *const Texture, .ret = f32, .virtual = true };
    pub fn getHeight(self: *const Texture) f32 {
        return cpp.bindVirtual(getHeight_sig)(self);
    }
    pub fn getSize(self: *const Texture) Vec2 {
        return .{ self.getWidth(), self.getHeight() };
    }
    /// The point of the texture that `draw` puts at its position, as a
    /// fraction of its size: `.{ 0.5, 0.5 }` centers it.
    pub const setAnchorPercent_sig: Signature = .{ .name = "setAnchorPercent", .this = *Texture, .args = &.{ f32, f32 }, .virtual = true };
    pub fn setAnchorPercent(self: *Texture, pct: Vec2) void {
        cpp.bindVirtual(setAnchorPercent_sig)(self, pct[0], pct[1]);
    }
    /// The same point, in pixels.
    pub const setAnchorPoint_sig: Signature = .{ .name = "setAnchorPoint", .this = *Texture, .args = &.{ f32, f32 }, .virtual = true };
    pub fn setAnchorPoint(self: *Texture, point: Vec2) void {
        cpp.bindVirtual(setAnchorPoint_sig)(self, point[0], point[1]);
    }
    /// Back to the top-left corner.
    pub const resetAnchor_sig: Signature = .{ .name = "resetAnchor", .this = *Texture, .virtual = true };
    pub fn resetAnchor(self: *Texture) void {
        cpp.bindVirtual(resetAnchor_sig)(self);
    }

    /// Every virtual function `ofTexture.h` declares, in header order.
    /// `using ofBaseDraws::draw;` is the first declaration of `draw` here,
    /// ahead of the two overrides.
    pub const cpp_virtuals: []const Signature = &.{
        allocate_data_sig,
        allocate_data_format_sig,
        allocate_sig,
        allocate_format_sig,
        allocate_arb_sig,
        allocate_arb_format_sig,
        allocate_pixels_sig,
        allocate_pixels_arb_sig,
        allocate_short_pixels_sig,
        allocate_short_pixels_arb_sig,
        allocate_float_pixels_sig,
        allocate_float_pixels_arb_sig,
        dtor_sig,
        cpp.firstNamed("draw"),
        draw_sig,
        draw_size_sig,
        getHeight_sig,
        getWidth_sig,
        setAnchorPercent_sig,
        setAnchorPoint_sig,
        resetAnchor_sig,
    };

    // texture coordinates

    /// `getCoordFromPoint(x, y)`: the texture coordinate of the pixel at
    /// `(x, y)`, normalized or in pixels as the texture's target wants.
    pub const getCoordFromPoint_sig: Signature = .{ .name = "getCoordFromPoint", .this = *const Texture, .args = &.{ f32, f32 }, .ret = GlmVec2 };
    pub fn getCoordFromPoint(self: *const Texture, point: Vec2) Vec2 {
        return cpp.bind(getCoordFromPoint_sig)(self, point[0], point[1]).to();
    }
    /// `getCoordFromPercent(x, y)`: the same for a fraction of its size.
    pub const getCoordFromPercent_sig: Signature = .{ .name = "getCoordFromPercent", .this = *const Texture, .args = &.{ f32, f32 }, .ret = GlmVec2 };
    pub fn getCoordFromPercent(self: *const Texture, pct: Vec2) Vec2 {
        return cpp.bind(getCoordFromPercent_sig)(self, pct[0], pct[1]).to();
    }
};
