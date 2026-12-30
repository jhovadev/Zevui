# Adding or changing a kit component

1. Write/modify the model in `framework/src/ui/kit/components/<category>/<name>.zig`.
   First line `//! Name — summary` becomes the registry description. Keep DVUI out.
2. Add tests in the same file (`std.testing.allocator` for anything that allocates).
3. If it needs rendering, add or extend an adapter in `framework/src/ui/kit/dvui/` and call
   it from `framework/src/ui/dvui_contract_test.zig` and `examples/ui-kit-gallery/gallery.zig`.
   Only use DVUI call shapes that already compile in Zevui (see `framework/testing/dvui_contract/dvui.zig`);
   when you need a new DVUI API, read it in the pinned DVUI source, use it, then extend the contract
   in the same change and verify with `just ui-kit-gallery` on a real machine.
4. Regenerate everything derived: `just kit-registry` then `python3 tools/kit_docs.py`.
5. Run `just kit-check` and `just kit-isolation`.

Never edit generated files by hand: `framework/src/ui/kit/kit.zig`, kit manifests in
`registry/components/` (they carry `"source": "native-ui-kit"`), `docs/component-api.md`,
`apps/initializr/src/lib/components.generated.json`, `packages/zevui-cli/registry*.json`.
