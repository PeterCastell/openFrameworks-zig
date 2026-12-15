//! GLFW 3.4, the library oF opens its window with: the parts of it a sketch
//! needs and oF does not pass on. GLFW is part of every oF release and
//! already linked.
//!
//! Two wrappers cover the usual cases, and are on `of` as well:
//!
//! ```zig
//! // in setup or later, once there is a window
//! of.setCursorMode(.disabled);                      // mouse look
//! if (!procs.init(of.getProcAddress)) return error.NoOpenGL;   // zigglgen's ProcTable
//! ```
//!
//! The rest is GLFW's own C API, under its own names. It has no C++ to bind,
//! so these are `extern fn`s: the glue does not check them. The window they
//! take is `glfwGetCurrentContext()`, which is oF's during any app method.
pub const Window = opaque {};
pub const Cursor = opaque {};
/// `GLFWglproc`. It coerces to the `*const anyopaque` some loaders use.
pub const Proc = *const fn () callconv(.c) void;

/// How the window treats the mouse pointer: the values of `GLFW_CURSOR`.
pub const CursorMode = enum(c_int) {
    /// Visible and free.
    normal = GLFW_CURSOR_NORMAL,
    /// Invisible over the window, but free to leave it.
    hidden = GLFW_CURSOR_HIDDEN,
    /// Invisible and held by the window. The mouse position then has no
    /// limits, so the difference from one event to the next is always the
    /// full movement: what a first-person camera wants.
    disabled = GLFW_CURSOR_DISABLED,
    /// Visible, but kept inside the window.
    captured = GLFW_CURSOR_CAPTURED,
};

/// `glfwSetInputMode(window, GLFW_CURSOR, mode)` on oF's window. Does
/// nothing before there is one, so call it from `setup` or later.
///
/// oF's `hideCursor` is `.disabled` in fullscreen and game mode but only
/// `.hidden` in a window, and its `showCursor` is `.normal`.
pub fn setCursorMode(mode: CursorMode) void {
    const window = glfwGetCurrentContext() orelse return;
    glfwSetInputMode(window, GLFW_CURSOR, @backingInt(mode));
}

/// `glfwGetProcAddress(name)`: the address of an OpenGL function, or null if
/// the context has no such function. For an OpenGL loader, once there is a
/// window: zigglgen's `ProcTable.init` takes this function as it is.
pub fn getProcAddress(name: [*:0]const u8) ?Proc {
    return glfwGetProcAddress(name);
}

pub extern fn glfwGetCurrentContext() callconv(.c) ?*Window;
pub extern fn glfwGetProcAddress(name: [*:0]const u8) callconv(.c) ?Proc;
pub extern fn glfwExtensionSupported(name: [*:0]const u8) callconv(.c) c_int;

pub extern fn glfwGetInputMode(window: *Window, mode: c_int) callconv(.c) c_int;
pub extern fn glfwSetInputMode(window: *Window, mode: c_int, value: c_int) callconv(.c) void;
pub extern fn glfwRawMouseMotionSupported() callconv(.c) c_int;
pub extern fn glfwGetCursorPos(window: *Window, x: *f64, y: *f64) callconv(.c) void;
pub extern fn glfwSetCursorPos(window: *Window, x: f64, y: f64) callconv(.c) void;
pub extern fn glfwCreateStandardCursor(shape: c_int) callconv(.c) ?*Cursor;
pub extern fn glfwSetCursor(window: *Window, cursor: ?*Cursor) callconv(.c) void;
pub extern fn glfwDestroyCursor(cursor: *Cursor) callconv(.c) void;

// input modes, for `glfwGetInputMode` and `glfwSetInputMode`
pub const GLFW_CURSOR = 0x00033001;
pub const GLFW_STICKY_KEYS = 0x00033002;
pub const GLFW_STICKY_MOUSE_BUTTONS = 0x00033003;
pub const GLFW_LOCK_KEY_MODS = 0x00033004;
pub const GLFW_RAW_MOUSE_MOTION = 0x00033005;

// values for `GLFW_CURSOR`; see `CursorMode`
pub const GLFW_CURSOR_NORMAL = 0x00034001;
pub const GLFW_CURSOR_HIDDEN = 0x00034002;
pub const GLFW_CURSOR_DISABLED = 0x00034003;
pub const GLFW_CURSOR_CAPTURED = 0x00034004;

// shapes for `glfwCreateStandardCursor`
pub const GLFW_ARROW_CURSOR = 0x00036001;
pub const GLFW_IBEAM_CURSOR = 0x00036002;
pub const GLFW_CROSSHAIR_CURSOR = 0x00036003;
pub const GLFW_POINTING_HAND_CURSOR = 0x00036004;
pub const GLFW_RESIZE_EW_CURSOR = 0x00036005;
pub const GLFW_RESIZE_NS_CURSOR = 0x00036006;
pub const GLFW_RESIZE_NWSE_CURSOR = 0x00036007;
pub const GLFW_RESIZE_NESW_CURSOR = 0x00036008;
pub const GLFW_RESIZE_ALL_CURSOR = 0x00036009;
pub const GLFW_NOT_ALLOWED_CURSOR = 0x0003600A;
