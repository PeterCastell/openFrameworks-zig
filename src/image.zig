//! ofImage.h: loading and saving images, from files and from memory.
//!
//! ```zig
//! of.disableArbTex();                          // for a `sampler2D`; see `texture.zig`
//! if (!of.loadImage(&tex, "sky.png", .{})) return error.NoSky;
//!
//! if (!of.saveImage(&pix, "out.jpg", .{ .quality = .high })) return error.NotSaved;
//! ```
//!
//! `loadImage` and `saveImage` are each one function over oF's overloads:
//! the first argument is a `*Texture`, `*Pixels`, `*ShortPixels` or
//! `*FloatPixels` to load, and a pointer to any of the last three to save.
//! Loading a texture needs the window, so call it from `setup` or later;
//! the rest work without one. Every function reports whether it succeeded,
//! and says why not through `ofLogError`.
//!
//! The first row of an image is its top one. In a texture that is v = 0,
//! where OpenGL's own convention is the bottom; `loadImageFlipped` has it
//! the other way up.
//!
//! `ofImage` itself, which holds an `ofPixels` and an `ofTexture` and keeps
//! them in step, is not bound. A `Pixels` and a `Texture` do the same work.
const cpp = @import("cpp_bindgen");
const Signature = cpp.Signature;
const Ref = cpp.Ref;
const Path = @import("string.zig").Path;
const Buffer = @import("buffer.zig").Buffer;
const Texture = @import("texture.zig").Texture;
const pixels = @import("pixels.zig");

const Pixels = pixels.Pixels;
const ShortPixels = pixels.ShortPixels;
const FloatPixels = pixels.FloatPixels;

/// `ofImageLoadSettings`, with oF's defaults. The four flags are for JPEGs
/// and do nothing to other formats.
pub const ImageLoadSettings = extern struct {
    /// Decode slower, for better quality.
    accurate: bool = false,
    /// Turn the image as its Exif orientation says.
    exifRotate: bool = false,
    /// Decode to grayscale.
    grayscale: bool = false,
    /// Keep a CMYK image's channels instead of converting to RGB.
    separateCMYK: bool = false,
    /// More of FreeImage's load flags, for any format.
    freeImageFlags: i32 = 0,

    pub const cpp_name = "ofImageLoadSettings";
    pub const cpp_kind: cpp.Kind = .@"struct";
    /// Its member initializers make the constructor non-trivial, so it is
    /// not a `.c_struct`.
    pub const cpp_abi: cpp.ClassAbi = .trivial_copy;
};

/// `ofImageQualityType`: how much a JPEG is compressed, from a ratio of
/// 100:1 for `best` to 10:1 for `worst`.
pub const ImageQuality = enum(i32) {
    best = 0,
    high = 1,
    medium = 2,
    low = 3,
    worst = 4,
    pub const cpp_name = "ofImageQualityType";
    pub const cpp_kind: cpp.Kind = .@"enum";
};

/// `ofImageFormat`, for saving to a buffer. FreeImage writes only some of
/// these.
///
/// The values past `sgi` are wrong in oF 0.12.1 for Visual Studio. Its
/// FreeImage is built without EXR, which moves every later format down by
/// one: `.jp2` writes a PFM, and `.pfm` fails. To save one of those, use
/// `saveImage`, which goes by the extension of the file.
pub const ImageFormat = enum(i32) {
    bmp = 0,
    ico = 1,
    jpeg = 2,
    jng = 3,
    koala = 4,
    /// `OF_IMAGE_FORMAT_IFF`, too
    lbm = 5,
    mng = 6,
    pbm = 7,
    pbmraw = 8,
    pcd = 9,
    pcx = 10,
    pgm = 11,
    pgmraw = 12,
    png = 13,
    ppm = 14,
    ppmraw = 15,
    ras = 16,
    targa = 17,
    tiff = 18,
    wbmp = 19,
    psd = 20,
    cut = 21,
    xbm = 22,
    xpm = 23,
    dds = 24,
    gif = 25,
    hdr = 26,
    faxg3 = 27,
    sgi = 28,
    exr = 29,
    j2k = 30,
    jp2 = 31,
    pfm = 32,
    pict = 33,
    raw = 34,
    pub const cpp_name = "ofImageFormat";
    pub const cpp_kind: cpp.Kind = .@"enum";
};

// loading

const Settings = Ref(*const ImageLoadSettings);
pub const ofLoadImage_texture_sig: Signature = .{ .name = "ofLoadImage", .args = &.{ Ref(*Texture), Ref(*const Path), Settings }, .ret = bool };
pub const ofLoadImage_pixels_sig: Signature = .{ .name = "ofLoadImage", .args = &.{ Ref(*Pixels), Ref(*const Path), Settings }, .ret = bool };
pub const ofLoadImage_short_pixels_sig: Signature = .{ .name = "ofLoadImage", .args = &.{ Ref(*ShortPixels), Ref(*const Path), Settings }, .ret = bool };
pub const ofLoadImage_float_pixels_sig: Signature = .{ .name = "ofLoadImage", .args = &.{ Ref(*FloatPixels), Ref(*const Path), Settings }, .ret = bool };
/// `ofLoadImage(dst, path, settings)`: loads the file into `dst`, a
/// `*Texture`, `*Pixels`, `*ShortPixels` or `*FloatPixels`. Pixels are
/// converted to the channel type of `dst`; a texture has 8 bits a channel,
/// or floats from a `.hdr` (and an `.exr`, which the FreeImage of oF 0.12.1
/// for Visual Studio cannot read).
///
/// `file` is a path under `bin/data` or an absolute one, or an `http` or
/// `https` URL, which is downloaded. oF tries it as a URL first, and on
/// Windows refuses an absolute path that has both forward slashes and
/// spaces as a "malformed uri": write that one with backslashes.
///
/// Returns `false` without a call for a `file` that `string.Path` cannot
/// hold.
pub fn loadImage(dst: anytype, file: []const u8, settings: ImageLoadSettings) bool {
    const sig = comptime switch (@TypeOf(dst)) {
        *Texture => ofLoadImage_texture_sig,
        *Pixels => ofLoadImage_pixels_sig,
        *ShortPixels => ofLoadImage_short_pixels_sig,
        *FloatPixels => ofLoadImage_float_pixels_sig,
        else => @compileError("loadImage: " ++ @typeName(@TypeOf(dst)) ++ " is not a *Texture, *Pixels, *ShortPixels or *FloatPixels"),
    };
    var path = Path.init(file) orelse return false;
    defer path.deinit();
    return cpp.bind(sig)(dst, &path, &settings);
}

pub const ofLoadImage_texture_flip_sig: Signature = .{ .name = "ofLoadImage", .args = &.{ Ref(*Texture), Ref(*const Path), bool, Settings }, .ret = bool };
/// `ofLoadImage(tex, path, true, settings)`: as `loadImage`, with the
/// bottom row of the image at v = 0.
pub fn loadImageFlipped(tex: *Texture, file: []const u8, settings: ImageLoadSettings) bool {
    var path = Path.init(file) orelse return false;
    defer path.deinit();
    return cpp.bind(ofLoadImage_texture_flip_sig)(tex, &path, true, &settings);
}

pub const ofLoadImage_texture_buffer_sig: Signature = .{ .name = "ofLoadImage", .args = &.{ Ref(*Texture), Ref(*const Buffer), Settings }, .ret = bool };
pub const ofLoadImage_pixels_buffer_sig: Signature = .{ .name = "ofLoadImage", .args = &.{ Ref(*Pixels), Ref(*const Buffer), Settings }, .ret = bool };
pub const ofLoadImage_short_pixels_buffer_sig: Signature = .{ .name = "ofLoadImage", .args = &.{ Ref(*ShortPixels), Ref(*const Buffer), Settings }, .ret = bool };
pub const ofLoadImage_float_pixels_buffer_sig: Signature = .{ .name = "ofLoadImage", .args = &.{ Ref(*FloatPixels), Ref(*const Buffer), Settings }, .ret = bool };
/// `ofLoadImage(dst, buffer, settings)`: as `loadImage`, from the bytes of
/// an image file in memory, `of.Buffer.init(@embedFile("sky.png"))` say.
/// The format is recognized from the bytes. A texture always gets 8 bits a
/// channel.
pub fn loadImageBuffer(dst: anytype, buffer: *const Buffer, settings: ImageLoadSettings) bool {
    const sig = comptime switch (@TypeOf(dst)) {
        *Texture => ofLoadImage_texture_buffer_sig,
        *Pixels => ofLoadImage_pixels_buffer_sig,
        *ShortPixels => ofLoadImage_short_pixels_buffer_sig,
        *FloatPixels => ofLoadImage_float_pixels_buffer_sig,
        else => @compileError("loadImageBuffer: " ++ @typeName(@TypeOf(dst)) ++ " is not a *Texture, *Pixels, *ShortPixels or *FloatPixels"),
    };
    return cpp.bind(sig)(dst, buffer, &settings);
}

// saving

/// The default argument of `ofSaveImage` to a file.
pub const ImageSaveOptions = struct {
    /// For a JPEG; other formats ignore it, with a warning.
    quality: ImageQuality = .best,
};
pub const ofSaveImage_pixels_sig: Signature = .{ .name = "ofSaveImage", .args = &.{ Ref(*const Pixels), Ref(*const Path), ImageQuality }, .ret = bool };
pub const ofSaveImage_short_pixels_sig: Signature = .{ .name = "ofSaveImage", .args = &.{ Ref(*const ShortPixels), Ref(*const Path), ImageQuality }, .ret = bool };
pub const ofSaveImage_float_pixels_sig: Signature = .{ .name = "ofSaveImage", .args = &.{ Ref(*const FloatPixels), Ref(*const Path), ImageQuality }, .ret = bool };
/// `ofSaveImage(pix, path, qualityLevel)`: writes `pix` to a file, in the
/// format of its extension, making the directories it needs. `file` is a
/// path under `bin/data` or an absolute one.
///
/// `true` means that a file was written, not that it holds the image: the
/// format must fit the channel type, and nothing checks that it does.
///
/// - `Pixels`: `.png`, `.bmp`, `.tga` and `.tiff` are exact.
/// - `ShortPixels`: `.png` and `.tiff` are exact. A `.bmp` or `.tga` is
///   garbage.
/// - `FloatPixels`: `.tiff` is exact, and so is `.pfm` for 1 or 3 channels.
///   `.hdr` takes 3 channels and keeps 8 bits of precision. A `.png`,
///   `.bmp` or `.tga` is garbage.
///
/// A `.jpg` takes any of them, converted to 8-bit RGB.
pub fn saveImage(pix: anytype, file: []const u8, opts: ImageSaveOptions) bool {
    const sig = comptime switch (@TypeOf(pix)) {
        *Pixels, *const Pixels => ofSaveImage_pixels_sig,
        *ShortPixels, *const ShortPixels => ofSaveImage_short_pixels_sig,
        *FloatPixels, *const FloatPixels => ofSaveImage_float_pixels_sig,
        else => @compileError("saveImage: " ++ @typeName(@TypeOf(pix)) ++ " is not a pointer to Pixels, ShortPixels or FloatPixels"),
    };
    var path = Path.init(file) orelse return false;
    defer path.deinit();
    return cpp.bind(sig)(pix, &path, opts.quality);
}

/// The default arguments of `ofSaveImage` to a buffer.
pub const ImageSaveBufferOptions = struct {
    format: ImageFormat = .png,
    /// For a JPEG; other formats ignore it.
    quality: ImageQuality = .best,
};
pub const ofSaveImage_pixels_buffer_sig: Signature = .{ .name = "ofSaveImage", .args = &.{ Ref(*const Pixels), Ref(*Buffer), ImageFormat, ImageQuality }, .ret = bool };
pub const ofSaveImage_short_pixels_buffer_sig: Signature = .{ .name = "ofSaveImage", .args = &.{ Ref(*const ShortPixels), Ref(*Buffer), ImageFormat, ImageQuality }, .ret = bool };
pub const ofSaveImage_float_pixels_buffer_sig: Signature = .{ .name = "ofSaveImage", .args = &.{ Ref(*const FloatPixels), Ref(*Buffer), ImageFormat, ImageQuality }, .ret = bool };
/// `ofSaveImage(pix, buffer, format, qualityLevel)`: as `saveImage`, but
/// the bytes of the file replace what is in `buffer`.
pub fn saveImageBuffer(pix: anytype, buffer: *Buffer, opts: ImageSaveBufferOptions) bool {
    const sig = comptime switch (@TypeOf(pix)) {
        *Pixels, *const Pixels => ofSaveImage_pixels_buffer_sig,
        *ShortPixels, *const ShortPixels => ofSaveImage_short_pixels_buffer_sig,
        *FloatPixels, *const FloatPixels => ofSaveImage_float_pixels_buffer_sig,
        else => @compileError("saveImageBuffer: " ++ @typeName(@TypeOf(pix)) ++ " is not a pointer to Pixels, ShortPixels or FloatPixels"),
    };
    return cpp.bind(sig)(pix, buffer, opts.format, opts.quality);
}
