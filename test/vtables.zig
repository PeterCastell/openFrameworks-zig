//! The vtable layouts the bindings claim, and Zig subclasses built on them.
//!
//! Every class with a `cpp_virtuals` list is checked against the vtables the
//! C++ compiler emitted (`cpp.verifyVtable`): each method slot must hold the
//! definition the computed layout says. That check cannot see an entry
//! missing from the very end of a table, so the layouts are also compared
//! with clang's `-fdump-vtable-layouts` for oF 0.12.1, read from a
//! translation unit that constructs one of each: slot for slot for the
//! classes with one table, by length for `ofBaseApp`'s two.
//!
//! The dumps differ by ABI, and so do the expectations. MSVC gives a class
//! one destructor slot and reverses each group of overloads; Itanium (macOS)
//! gives it two, complete then deleting, and keeps the header's order.
const std = @import("std");
const builtin = @import("builtin");
const cpp = @import("cpp_bindgen");
const of = @import("of");
/// Which addons the build has, for the tests that need one.
const options = @import("of_options");

const msvc = builtin.target.abi == .msvc;

const Node = of.Node;
const Camera = of.Camera;
const EasyCam = of.EasyCam;
const Light = of.Light;
const Primitive = of.primitives.Primitive;
const BoxPrimitive = of.primitives.BoxPrimitive;

// computed layouts, against clang's

const Want = struct { kind: cpp.vtable.SlotKind, name: []const u8, args: usize, owner: type };

/// The destructor's slots: MSVC's one deleting destructor, or Itanium's
/// complete destructor and deleting destructor.
fn d(comptime owner: type) []const Want {
    const deleting: Want = .{ .kind = .dtor_deleting, .name = "~", .args = 0, .owner = owner };
    if (msvc) return &.{deleting};
    return &.{ .{ .kind = .dtor_complete, .name = "~", .args = 0, .owner = owner }, deleting };
}
fn m(comptime name: []const u8, comptime args: usize, comptime owner: type) Want {
    return .{ .kind = .method, .name = name, .args = args, .owner = owner };
}

/// Two overloads as the header declares them, in their slot order: MSVC
/// reverses a group of overloads, Itanium keeps it.
fn overloads(comptime first: Want, comptime second: Want) []const Want {
    return if (msvc) &.{ second, first } else &.{ first, second };
}

fn expectLayout(comptime T: type, comptime want: []const Want) !void {
    const tables = comptime cpp.vtable.tables(T);
    try std.testing.expectEqual(1, tables.len);
    const slots = tables[0].slots;
    try std.testing.expectEqual(want.len, slots.len);
    inline for (want, slots, 0..) |w, s, i| {
        errdefer std.debug.print("{s}: slot {d}\n", .{ @typeName(T), i });
        try std.testing.expectEqual(w.kind, s.kind);
        try std.testing.expectEqualStrings(w.name, s.sig.name);
        try std.testing.expectEqual(w.args, s.sig.args.len);
        try std.testing.expectEqual(w.owner, s.owner);
    }
}

/// `ofNode`'s slots. The header declares `customDraw(renderer)` before
/// `customDraw()`.
fn nodeSlots(comptime dtor: type, comptime draw_r: type, comptime draw: type, comptime pos: type, comptime ori: type) []const Want {
    return d(dtor) ++ overloads(m("customDraw", 1, draw_r), m("customDraw", 0, Node)) ++ &[_]Want{
        m("draw", 0, draw),
        m("onPositionChanged", 0, pos),
        m("onOrientationChanged", 0, ori),
        m("onScaleChanged", 0, Node),
    };
}

test "node layouts match clang's" {
    try expectLayout(Node, nodeSlots(Node, Node, Node, Node, Node));
    try expectLayout(Primitive, nodeSlots(Primitive, Node, Primitive, Node, Node));
    try expectLayout(BoxPrimitive, nodeSlots(BoxPrimitive, Node, Primitive, Node, Node));
    try expectLayout(Light, nodeSlots(Light, Light, Node, Light, Light));
    // The header declares `begin()` before `begin(viewport)`.
    try expectLayout(Camera, nodeSlots(Camera, Node, Node, Node, Node) ++
        overloads(m("begin", 0, Camera), m("begin", 1, Camera)) ++ &[_]Want{m("end", 0, Camera)});
    try expectLayout(EasyCam, nodeSlots(EasyCam, Node, Node, EasyCam, Node) ++
        overloads(m("begin", 0, EasyCam), m("begin", 1, EasyCam)) ++ &[_]Want{m("end", 0, Camera)});
}

/// The material interface, in header order: no virtual function of either
/// class is overloaded, so MSVC keeps the order. `T` defines the getters
/// through `updateEnvironmentMaps`; `isBound`, `bind` and `unbind` follow.
fn materialSlots(comptime T: type, comptime unbind: type) []const Want {
    return d(T) ++ &[_]Want{
        m("getDiffuseColor", 0, T),
        m("getAmbientColor", 0, T),
        m("getSpecularColor", 0, T),
        m("getEmissiveColor", 0, T),
        m("getShininess", 0, T),
        m("begin", 0, T),
        m("end", 0, T),
        m("hasDepthShader", 0, T),
        m("getShadowDepthShader", 2, T),
        m("getShader", 3, T),
        m("setCustomShader", 1, T),
        m("uploadMatrices", 2, T),
        m("updateMaterial", 2, T),
        m("updateLights", 2, T),
        m("updateShadows", 2, T),
        m("updateEnvironmentMaps", 2, T),
        m("isBound", 0, of.material.BaseMaterial),
        m("bind", 1, of.material.BaseMaterial),
        m("unbind", 1, unbind),
    };
}

test "ofBaseApp's two tables have clang's lengths" {
    // MSVC: 48 and 6 entries in clang's dump, each counting the RTTI word.
    // Itanium: 50 and 8, each counting `offset_to_top` and the RTTI word,
    // with the extra destructor slot in both.
    const tables = comptime cpp.vtable.tables(of.BaseApp);
    try std.testing.expectEqual(2, tables.len);
    try std.testing.expectEqual(if (msvc) 47 else 48, tables[0].slots.len);
    try std.testing.expectEqual(if (msvc) 5 else 6, tables[1].slots.len);
    try std.testing.expectEqual(8, tables[1].offset);
}

test "mesh, material, font and rectangle layouts match clang's" {
    const Mesh = of.Mesh;
    try expectLayout(Mesh, d(Mesh) ++ &[_]Want{
        m("enableNormals", 0, Mesh),
        m("disableNormals", 0, Mesh),
        m("usingNormals", 0, Mesh),
        m("enableColors", 0, Mesh),
        m("disableColors", 0, Mesh),
        m("usingColors", 0, Mesh),
        m("enableTextures", 0, Mesh),
        m("disableTextures", 0, Mesh),
        m("usingTextures", 0, Mesh),
        m("enableIndices", 0, Mesh),
        m("disableIndices", 0, Mesh),
        m("usingIndices", 0, Mesh),
        m("draw", 1, Mesh),
    });
    const BaseMaterial = of.material.BaseMaterial;
    try expectLayout(BaseMaterial, materialSlots(BaseMaterial, BaseMaterial));
    try expectLayout(of.Material, materialSlots(of.Material, of.Material));
    try expectLayout(of.Font, d(of.Font));
    try expectLayout(of.OfRectangle, d(of.OfRectangle));
}

/// A group of overloads as the header declares them, in their slot order:
/// MSVC reverses the whole group, Itanium keeps it.
fn group(comptime ws: []const Want) []const Want {
    if (!msvc) return ws;
    return comptime blk: {
        var r: [ws.len]Want = undefined;
        for (ws, 0..) |w, i| r[ws.len - 1 - i] = w;
        const out = r;
        break :blk &out;
    };
}

test "texture layouts match clang's" {
    const BaseDraws = of.BaseDraws;
    const Texture = of.Texture;
    // `ofBaseDraws` declares five `draw`s, the two `ofTexture` overrides
    // first; then the size and anchor functions, most overridden.
    const tail = comptime &[_]Want{
        m("getHeight", 0, Texture),
        m("getWidth", 0, Texture),
        m("getSize", 0, BaseDraws),
        m("setAnchorPercent", 2, Texture),
        m("setAnchorPoint", 2, Texture),
        m("resetAnchor", 0, Texture),
    };
    const draws = comptime group(&.{
        m("draw", 2, Texture),
        m("draw", 4, Texture),
        m("draw", 1, BaseDraws),
        m("draw", 1, BaseDraws),
        m("draw", 3, BaseDraws),
    });
    // `ofTexture`'s twelve `allocate` overloads, a new group of its own.
    const allocates = comptime group(&.{
        m("allocate", 1, Texture), m("allocate", 3, Texture),
        m("allocate", 3, Texture), m("allocate", 5, Texture),
        m("allocate", 4, Texture), m("allocate", 6, Texture),
        m("allocate", 1, Texture), m("allocate", 2, Texture),
        m("allocate", 1, Texture), m("allocate", 2, Texture),
        m("allocate", 1, Texture), m("allocate", 2, Texture),
    });
    try expectLayout(Texture, d(Texture) ++ draws ++ tail ++ allocates);
}

// the new value types, which need no window

test "buffer, path and texture handles" {
    var buf = of.Buffer.init("v 0 0 0\n");
    defer buf.deinit();
    try std.testing.expectEqualStrings("v 0 0 0\n", buf.slice());
    var empty = of.Buffer.initEmpty();
    defer empty.deinit();
    try std.testing.expectEqual(0, empty.len());

    var p = of.string.Path.init("models/teapot.obj").?;
    defer p.deinit();
    var s = p.toString();
    defer s.deinit();
    try std.testing.expectEqualStrings("models/teapot.obj", s.slice());

    // No GL texture until `allocate`, which needs a window.
    var tex: of.Texture = undefined;
    tex.init();
    defer tex.deinit();
    try std.testing.expect(!tex.isAllocated());
    try std.testing.expectEqual(0, tex.getWidth());
    try std.testing.expectEqual(0, tex.baseDraws().getWidth()); // the same call, through ofBaseDraws's vtable
}

/// A 5 by 3 image whose every channel differs, in any of the pixel types.
fn testImage(comptime P: type, comptime T: type, channels: usize) P {
    var p: P = .init();
    p.allocate(5, 3, channels);
    for (p.getData(), 0..) |*v, i| v.* = if (T == f32) @as(f32, @floatFromInt(i)) / 100 else @intCast(i * 3);
    return p;
}

test "pixels: filling, reading and the formats" {
    var p: of.Pixels = .init();
    defer p.deinit();
    try std.testing.expect(!p.isAllocated());
    try std.testing.expectEqual(0, p.getData().len);

    p.setFromPixels(&.{ 1, 2, 3, 4, 5, 6 }, 2, 1, 3);
    try std.testing.expect(p.isAllocated());
    try std.testing.expectEqual(2, p.getWidth());
    try std.testing.expectEqual(1, p.getHeight());
    try std.testing.expectEqual(of.PixelFormat.rgb, p.getPixelFormat());
    try std.testing.expectEqual(of.ImageType.color, p.getImageType());
    try std.testing.expectEqual(6, p.getTotalBytes());
    try std.testing.expectEqual(of.Color.rgb(4, 5, 6), p.getColor(1, 0));
    try std.testing.expectEqual(p.getColor(1, 0), p.getColorAt(p.getPixelIndex(1, 0)));

    p.swapRgb();
    try std.testing.expectEqual(of.PixelFormat.bgr, p.getPixelFormat());
    try std.testing.expectEqualSlices(u8, &.{ 3, 2, 1, 6, 5, 4 }, p.getDataConst());
    p.swapRgb();
    p.setImageType(.color_alpha);
    try std.testing.expectEqualSlices(u8, &.{ 1, 2, 3, 255, 4, 5, 6, 255 }, p.getDataConst());
    p.setChannelValue(3, 9);
    p.setColor(0, 0, of.Color.rgba(7, 7, 7, 8));
    try std.testing.expectEqualSlices(u8, &.{ 7, 7, 7, 8, 4, 5, 6, 9 }, p.getDataConst());
    p.set(200);
    try std.testing.expectEqualSlices(u8, &@as([8]u8, @splat(200)), p.getDataConst());

    // Rows 4 bytes apart, the last without its padding.
    p.setFromAlignedPixels(&.{ 1, 2, 3, 0, 4, 5, 6 }, 1, 2, 3, 4);
    try std.testing.expectEqualSlices(u8, &.{ 1, 2, 3, 4, 5, 6 }, p.getDataConst());

    // oF's own memory for a planar format is a third short: why the
    // wrappers refuse one, except over memory of the caller's.
    of.bind(of.Pixels.allocate_format_sig)(&p, 4, 4, .nv12);
    try std.testing.expectEqual(24, p.getTotalBytes());
    try std.testing.expectEqual(16, p.size());

    var mine = [_]u8{ 1, 2, 3, 4 };
    p.setFromExternalPixels(&mine, 2, 2, 1);
    p.setColorAll(of.Color.white);
    try std.testing.expectEqualSlices(u8, &@as([4]u8, @splat(255)), &mine);
    p.clear();
    try std.testing.expect(!p.isAllocated());
}

test "pixels: editing, in every channel type" {
    inline for (.{ .{ of.Pixels, u8 }, .{ of.ShortPixels, u16 }, .{ of.FloatPixels, f32 } }) |t| {
        const P, const T = t;
        errdefer std.debug.print("{s}\n", .{@typeName(T)});
        var src = testImage(P, T, 3);
        defer src.deinit();
        var dst: P = .init();
        defer dst.deinit();

        // An odd width, which oF's own `mirrorTo` gets wrong, in types
        // whose rows it cuts short.
        for ([_][2]bool{ .{ true, false }, .{ false, true }, .{ true, true } }) |flip| {
            src.mirrorTo(&dst, flip[0], flip[1]);
            for (0..3) |y| for (0..5) |x| try std.testing.expectEqual(
                src.getColor(if (flip[1]) 4 - x else x, if (flip[0]) 2 - y else y),
                dst.getColor(x, y),
            );
        }

        src.rotate90To(&dst, 1);
        try std.testing.expectEqual(3, dst.getWidth());
        try std.testing.expectEqual(5, dst.getHeight());
        try std.testing.expectEqual(src.getColor(0, 0), dst.getColor(2, 0));
        dst.rotate90(-1);
        try std.testing.expectEqualSlices(T, src.getDataConst(), dst.getDataConst());

        src.cropTo(&dst, 1, 1, 2, 2);
        try std.testing.expectEqual(12, dst.size());
        try std.testing.expectEqual(src.getColor(2, 2), dst.getColor(1, 1));

        // oF's own `pasteInto` writes past the end of the wider types.
        var sheet: P = .initCopy(&src);
        defer sheet.deinit();
        sheet.set(0);
        try std.testing.expect(dst.pasteInto(&sheet, 3, 1));
        try std.testing.expectEqual(dst.getColor(1, 1), sheet.getColor(4, 2));
        try std.testing.expectEqual(dst.getColor(0, 0), sheet.getColor(3, 1));
        try std.testing.expectEqual(0, sheet.getColor(2, 1).r);
        try std.testing.expect(!dst.pasteInto(&sheet, 4, 1));

        try std.testing.expect(src.resize(10, 6, .nearest_neighbor));
        try std.testing.expectEqual(180, src.size());
        try std.testing.expectEqual(src.getColor(1, 1), src.getColor(2, 2));
        try std.testing.expect(!src.resize(5, 3, .bilinear));
        try std.testing.expectEqual(10, src.getWidth());
    }
}

test "images: to a buffer and back, and to a file and back" {
    var src = testImage(of.Pixels, u8, 4);
    defer src.deinit();
    var buf = of.Buffer.initEmpty();
    defer buf.deinit();
    var back: of.Pixels = .init();
    defer back.deinit();

    try std.testing.expect(of.saveImageBuffer(&src, &buf, .{}));
    try std.testing.expectEqualStrings("\x89PNG", buf.slice()[0..4]);
    try std.testing.expect(of.loadImageBuffer(&back, &buf, .{}));
    try std.testing.expectEqual(of.PixelFormat.rgba, back.getPixelFormat());
    try std.testing.expectEqualSlices(u8, src.getDataConst(), back.getDataConst());

    try std.testing.expect(of.saveImageBuffer(&src, &buf, .{ .format = .jpeg, .quality = .worst }));
    try std.testing.expectEqualStrings("\xff\xd8\xff", buf.slice()[0..3]);

    // Floats, through a format that holds them.
    var floats = testImage(of.FloatPixels, f32, 3);
    defer floats.deinit();
    var floats_back: of.FloatPixels = .init();
    defer floats_back.deinit();
    try std.testing.expect(of.saveImageBuffer(&floats, &buf, .{ .format = .tiff }));
    try std.testing.expect(of.loadImageBuffer(&floats_back, &buf, .{}));
    try std.testing.expectEqualSlices(f32, floats.getDataConst(), floats_back.getDataConst());
    var shorts = testImage(of.ShortPixels, u16, 3);
    defer shorts.deinit();
    var shorts_back: of.ShortPixels = .init();
    defer shorts_back.deinit();
    try std.testing.expect(of.saveImageBuffer(&shorts, &buf, .{}));
    try std.testing.expect(of.loadImageBuffer(&shorts_back, &buf, .{}));
    try std.testing.expectEqualSlices(u16, shorts.getDataConst(), shorts_back.getDataConst());

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var path_buf: [of.string.Path.max_units]u8 = undefined;
    const dir = path_buf[0..try tmp.dir.realPath(std.testing.io, &path_buf)];
    const file = try std.fmt.allocPrint(std.testing.allocator, "{s}{c}pixels.png", .{ dir, std.fs.path.sep });
    defer std.testing.allocator.free(file);
    back.clear();
    try std.testing.expect(of.saveImage(&src, file, .{}));
    try std.testing.expect(of.loadImage(&back, file, .{}));
    try std.testing.expectEqualSlices(u8, src.getDataConst(), back.getDataConst());
}

test "texture: the switches, and a handle with no GL texture" {
    try std.testing.expect(of.getUsingArbTex());
    of.disableArbTex();
    try std.testing.expect(!of.getUsingArbTex());
    of.enableArbTex();
    of.enableNormalizedTexCoords();
    try std.testing.expect(of.getUsingNormalizedTexCoords());
    of.disableNormalizedTexCoords();
    of.disableTextureEdgeHack();
    try std.testing.expect(!of.isTextureEdgeHackEnabled());
    of.enableTextureEdgeHack();

    var tex: of.Texture = undefined;
    tex.init();
    defer tex.deinit();
    // Both getters log an error here, since nothing is allocated.
    const data = tex.getTextureData();
    try std.testing.expectEqual(0, data.textureID);
    try std.testing.expectEqual(@as(i32, of.texture.gl_texture_rectangle), data.textureTarget);
    try std.testing.expectEqual(@as(i32, of.texture.gl_clamp_to_edge), tex.getTextureDataConst().wrapModeVertical);
    try std.testing.expect(!tex.hasMipmap());
    tex.enableMipmap();
    try std.testing.expectEqual(@as(i32, of.texture.gl_linear_mipmap_linear), data.minFilter);
    tex.setCompression(.arb);
    try std.testing.expectEqual(of.texture.TexCompression.arb, data.compressionType);

    tex.setTextureMatrix(.scaling(.{ 2, 3, 1 }));
    try std.testing.expect(tex.isUsingTextureMatrix());
    try std.testing.expectEqual(of.Mat4.scaling(.{ 2, 3, 1 }), tex.getTextureMatrix());
    tex.disableTextureMatrix();
    try std.testing.expectEqual(of.Mat4.identity, tex.getTextureMatrix());

    var mask: of.Texture = undefined;
    mask.init();
    defer mask.deinit();
    try std.testing.expectEqual(null, tex.getAlphaMask());
    tex.setAlphaMask(&mask);
    try std.testing.expect(tex.getAlphaMask() != null);
    tex.disableAlphaMask();
    try std.testing.expectEqual(null, tex.getAlphaMask());
}

test "glfw links, and has no window here" {
    // The glue does not see an `extern fn`, so name every one.
    inline for (comptime std.meta.declarations(of.glfw)) |name| {
        if (@typeInfo(@TypeOf(@field(of.glfw, name))) == .@"fn") std.mem.doNotOptimizeAway(&@field(of.glfw, name));
    }
    try std.testing.expectEqual(null, of.glfw.glfwGetCurrentContext());
    of.setCursorMode(.disabled);
    // What zigglgen's ProcTable asks of a loader.
    const proc: ?*align(@alignOf(fn () callconv(.c) void)) const anyopaque = of.getProcAddress("glClear");
    try std.testing.expectEqual(null, proc);
}

test "assimp: a loader with no model" {
    if (!options.assimp) return error.SkipZigTest;
    const assimp = of.assimp;

    var model: assimp.ModelLoader = undefined;
    model.init();
    defer model.deinit();
    try std.testing.expect(!model.hasMeshes());
    try std.testing.expect(!model.hasAnimations());
    try std.testing.expectEqual(0, model.getMeshCount());
    try std.testing.expectEqual(null, model.getMeshHelper(0));
    try std.testing.expectEqual(null, model.getAnimation(0));
    try std.testing.expectEqual(null, model.getAssimpScene());
    var names = model.getMeshNames();
    defer names.deinit();
    try std.testing.expectEqual(0, names.items().len);

    // The transform is plain data until a draw uses it.
    model.setPosition(.{ 1, 2, 3 });
    try std.testing.expectEqual(of.Vec3{ 1, 2, 3 }, model.getPosition());
    model.setScale(.{ 2, 2, 2 });
    try std.testing.expectEqual(of.Vec3{ 2, 2, 2 }, model.getScale());
    // Radians in, radians out; the addon stores degrees between.
    model.setRotation(1, std.math.pi / 2.0, .{ 0, 1, 0 });
    try std.testing.expectEqual(2, model.getNumRotations());
    try std.testing.expectApproxEqAbs(std.math.pi / 2.0, model.getRotationAngle(1), 1e-6);
    try std.testing.expectEqual(of.Vec3{ 0, 1, 0 }, model.getRotationAxis(1));
    try std.testing.expectEqual(0, model.getRotationAngle(0));

    // A texture of a model's own, as `MeshHelper.addTexture` takes.
    var t: assimp.AssimpTexture = undefined;
    t.init();
    defer t.deinit();
    try std.testing.expect(!t.hasTexture());
    t.setTextureType(.normals);
    try std.testing.expectEqual(assimp.TextureType.normals, t.getTextureType());
    try std.testing.expect(!t.getTextureRef().isAllocated());

    try std.testing.expectEqual(@as(i32, 0x800008), @backingInt(assimp.LoadFlags.steps(.{ .triangulate = true, .flip_uvs = true })));
}

// layouts against the real vtables

test "the vtables match every cpp_virtuals" {
    inline for (.{
        of.app.BaseSoundInput, of.app.BaseSoundOutput,   of.BaseApp,
        Node,                  Camera,                   EasyCam,
        Light,                 Primitive,                BoxPrimitive,
        of.Mesh,               of.material.BaseMaterial, of.Material,
        of.Font,               of.OfRectangle,           of.BaseDraws,
        of.Texture,
    }) |T| {
        errdefer std.debug.print("{s}\n", .{@typeName(T)});
        try cpp.verifyVtable(T);
    }
}

// subclassing ofNode: protected virtual functions overridden from Zig

const Tracker = struct {
    cpp: of.Subclass(Node, Tracker, "cpp"),
    moves: std.ArrayList(of.Vec3) = .empty,
    scaled: u32 = 0,

    pub const cpp_overrides = .{
        .{ Node.onPositionChanged_sig, positionChanged },
        .{ Node.onScaleChanged_sig, scaleChanged },
    };

    fn positionChanged(self: *Tracker) void {
        self.moves.append(std.testing.allocator, self.cpp.base.getPosition()) catch @panic("oom");
    }

    fn scaleChanged(self: *Tracker) void {
        self.scaled += 1;
        // "super": ofNode's own protected onScaleChanged, by its mangled name.
        of.bind(Node.onScaleChanged_sig)(&self.cpp.base);
    }

    pub fn cpp_destroy(self: *Tracker) void {
        self.moves.deinit(std.testing.allocator);
    }
};

test "a Zig ofNode: the setters reach its protected overrides" {
    var t: Tracker = .{ .cpp = undefined };
    try t.cpp.initChecked();
    defer t.cpp.deinit();

    // ofNode::setPosition calls onPositionChanged() virtually, after the
    // position is stored.
    t.cpp.base.setPosition(.{ 1, 2, 3 });
    t.cpp.base.setPosition(.{ 4, 5, 6 });
    try std.testing.expectEqual(2, t.moves.items.len);
    try std.testing.expectEqual(of.Vec3{ 4, 5, 6 }, t.moves.items[1]);

    t.cpp.base.setScaleUniform(2);
    try std.testing.expectEqual(1, t.scaled);
}

// subclassing ofBaseApp, as `of.run` does

const TestApp = struct {
    cpp: of.Subclass(of.BaseApp, TestApp, "cpp"),
    setups: u32 = 0,
    keys: std.ArrayList(i32) = .empty,
    destroyed: *bool,

    pub const cpp_overrides = .{
        .{ of.BaseApp.setup_sig, setup },
        .{ of.BaseApp.keyPressed_sig, keyPressed },
    };

    fn setup(self: *TestApp) void {
        self.setups += 1;
    }

    fn keyPressed(self: *TestApp, args: *of.KeyEventArgs) void {
        self.keys.append(std.testing.allocator, args.key) catch @panic("oom");
        // "super": ofBaseApp's own keyPressed(ofKeyEventArgs&), which calls
        // the plain keyPressed(int) virtually; that one is not overridden.
        of.bind(of.BaseApp.keyPressed_sig)(&self.cpp.base, args);
    }

    pub fn cpp_destroy(self: *TestApp) void {
        self.keys.deinit(std.testing.allocator);
        self.destroyed.* = true;
    }
};

test "a Zig ofBaseApp: C++ reaches its overrides" {
    var destroyed = false;
    {
        var app: TestApp = .{ .cpp = undefined, .destroyed = &destroyed };
        try app.cpp.initChecked();
        defer app.cpp.deinit();

        // What oF's setup event does: ofBaseApp::setup(ofEventArgs&), whose
        // definition calls setup() virtually, and so reaches the override.
        var args: u8 = 0;
        of.bind(of.BaseApp.setup_args_sig)(&app.cpp.base, @ptrCast(&args));
        try std.testing.expectEqual(1, app.setups);

        // A virtual call from Zig, through the first vtable.
        var key = std.mem.zeroes(of.KeyEventArgs);
        key.key = 'a';
        of.bindVirtual(of.BaseApp.keyPressed_sig)(&app.cpp.base, &key);
        try std.testing.expectEqualSlices(i32, &.{'a'}, app.keys.items);
        try std.testing.expectEqual(0, app.cpp.base.mouseX);
    }
    // `deinit` ran `cpp_destroy` (the list was freed, or the allocator would
    // report a leak) and then ~ofBaseApp().
    try std.testing.expect(destroyed);
}

// subclassing ofMaterial: an override that returns a class by value

const Pulse = struct {
    cpp: of.Subclass(of.Material, Pulse, "cpp"),
    level: f32 = 0.5,

    pub const cpp_overrides = .{.{ of.Material.getDiffuseColor_sig, diffuse }};

    /// MSVC returns the color through a hidden pointer, which the adapter
    /// fills from this return value; Itanium returns it in registers.
    fn diffuse(self: *const Pulse) of.FloatColor {
        return of.FloatColor.rgb(self.level, 0, 1 - self.level);
    }
};

test "a Zig ofMaterial: a virtual call reaches an override returning a color" {
    var p: Pulse = .{ .cpp = undefined };
    try p.cpp.initChecked();
    defer p.cpp.deinit();

    p.level = 0.25;
    const c = p.cpp.base.getDiffuseColor(); // a virtual call, through the vtable
    try std.testing.expectEqual(0.25, c.r);
    try std.testing.expectEqual(0.75, c.b);
    // A slot it does not override still holds ofMaterial's own definition.
    p.cpp.base.setShininess(42);
    try std.testing.expectEqual(42, p.cpp.base.getShininess());
}
