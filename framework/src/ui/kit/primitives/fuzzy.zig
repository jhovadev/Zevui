//! Subsequence fuzzy matcher (Command, Combobox, Model Selector, Select search).
//! Scores: consecutive runs, word-start and prefix bonuses. Allocation-free.
const std = @import("std");

pub fn score(query: []const u8, candidate: []const u8) ?i32 {
    if (query.len == 0) return 0;
    var qi: usize = 0;
    var s: i32 = 0;
    var run: i32 = 0;
    var prev_match: ?usize = null;
    for (candidate, 0..) |c, ci| {
        if (qi >= query.len) break;
        if (std.ascii.toLower(c) == std.ascii.toLower(query[qi])) {
            var bonus: i32 = 1;
            if (ci == 0) bonus += 8 else if (!std.ascii.isAlphanumeric(candidate[ci - 1])) bonus += 6 else if (std.ascii.isUpper(c) and std.ascii.isLower(candidate[ci - 1])) bonus += 4;
            if (prev_match != null and prev_match.? + 1 == ci) {
                run += 1;
                bonus += 3 * run;
            } else run = 0;
            s += bonus;
            prev_match = ci;
            qi += 1;
        }
    }
    if (qi < query.len) return null;
    if (std.ascii.startsWithIgnoreCase(candidate, query)) s += if (candidate.len == query.len) 24 else 12;
    return s - @as(i32, @intCast(@min(candidate.len, 64) / 8));
}

pub const Hit = struct { index: u32, score: i32 };

/// Writes matching indices into `out` sorted by score desc (ties keep source order).
/// Returns the slice of `out` that was filled. Excess matches beyond `out.len` are dropped
/// after ranking only among retained items — size `out` to your visible maximum.
pub fn filter(query: []const u8, items: []const []const u8, out: []Hit) []Hit {
    var n: usize = 0;
    for (items, 0..) |it, i| {
        const sc = score(query, it) orelse continue;
        const hit = Hit{ .index = @intCast(i), .score = sc };
        if (n < out.len) {
            out[n] = hit;
            n += 1;
        } else {
            // replace the current worst if better
            var worst: usize = 0;
            for (out[1..n], 1..) |h, k| if (h.score < out[worst].score) {
                worst = k;
            };
            if (sc > out[worst].score) out[worst] = hit;
        }
    }
    std.sort.insertion(Hit, out[0..n], {}, struct {
        fn lt(_: void, a: Hit, b: Hit) bool {
            return a.score > b.score or (a.score == b.score and a.index < b.index);
        }
    }.lt);
    return out[0..n];
}

test "ranking prefers prefix and word starts" {
    var buf: [8]Hit = undefined;
    const items = [_][]const u8{ "Toggle Sidebar", "Open Settings", "settings.json", "Reset" };
    const hits = filter("set", &items, &buf);
    try std.testing.expectEqual(@as(usize, 3), hits.len); // Open Settings, settings.json, Reset (r-E-S-E-T? no: s,e,t)
    try std.testing.expectEqual(@as(u32, 2), hits[0].index);
    try std.testing.expect(score("xyz", "Reset") == null);
    try std.testing.expectEqual(@as(?i32, 0), score("", "anything"));
}

test "bounded output keeps best" {
    var buf: [1]Hit = undefined;
    const items = [_][]const u8{ "a_x_b", "ab" };
    const hits = filter("ab", &items, &buf);
    try std.testing.expectEqual(@as(u32, 1), hits[0].index);
}
