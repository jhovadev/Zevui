//! Binary-size probe: resolves a handful of kit icons through the active provider and
//! checksums their bytes so the data really lands in the binary.
//! Compare `zig build size-probe -Doptimize=ReleaseSmall -Denable_zlucide=true|false`.
const std = @import("std");
const zevui = @import("zevui");

pub fn main() void {
    const p = zevui.iconProvider();
    var sum: u32 = 0;
    // Runtime ids (volatile) so the provider's whole semantic set is measured, as in a real UI.
    var first: usize = 0;
    const vp: *volatile usize = &first;
    const ids = std.enums.values(zevui.ui.kit.IconId);
    for (ids[vp.*..]) |id| {
        const b = p.bytes(id) orelse id.fallback();
        for (b) |c| sum +%= c;
    }
    std.mem.doNotOptimizeAway(sum);
}
