# Toucan2 ZMK config

Personal ZMK firmware config for a beekeeb Toucan2: a wireless split 42-key
keyboard (3x6 + 3 thumb keys per side) with a display on the left half and a
trackpad on the right. Each half is a Seeed XIAO nRF52840 (`seeeduino_xiao_ble`).
The repo started as a copy of beekeeb's stock Toucan2 config.

## What the owner wants

- A heavily customised multi-layer layout, maintained as text in
  `config/toucan.keymap`. They find ZMK Studio too click-heavy and do not want
  a GUI workflow.
- Local builds through the Nix flake only. No Docker, no Homebrew, no global
  toolchain installs.
- They are new to ZMK and split keyboards. Explain ZMK concepts (hold-tap,
  combos, layers, behaviours) briefly when they first come up instead of
  assuming them.

## Layout of the repo

| Path | What it is |
| --- | --- |
| `config/toucan.keymap` | The keymap. This is the file to edit for layout work. |
| `config/west.yml` | Dependency manifest (ZMK, RGB widget, trackpad driver, zoom processor), pinned to commits. |
| `boards/shields/toucan/` | Shield definition: matrix, per-half `.conf` and `.overlay`, `toucan.dtsi` (includes the trackpad swipe mappings). |
| `boards/shields/nice_view_gem/` | Display widget code for the left half (C). |
| `flake.nix`, `flake.lock` | Local build. |
| `build.yaml`, `.github/workflows/build.yml` | GitHub Actions build, the upstream-supported path. |

`boards/shields/toucan/toucan.keymap` is the shield's default keymap; the one
in `config/` is what gets built.

## Building

```
nix build            # result/{toucan_left,toucan_right,settings_reset}.uf2
nix build -L         # same, with full compiler output
```

- Always build everything; the flake deliberately exposes no per-half
  targets, so the output names are always the same.
- The left half is the split central: it holds the keymap and ZMK Studio
  support. After a keymap-only change, flashing `toucan_left.uf2` is enough.
- Every build is a clean build: about 1.5 min. The first build on a machine
  also fetches dependencies (about 3.5 min).
- A broken keymap shows up as a devicetree or compiler error in `nix build -L`.

Pushing to GitHub also builds via Actions, using the official Zephyr SDK. Those
artifacts are the known-good fallback if a Nix-built image misbehaves.

## Flashing (manual, macOS)

1. Plug the half in over USB and double-tap its reset button. A drive whose
   name starts with `XIAO` mounts.
2. Copy the matching `.uf2` onto it. The drive ejects itself; a "not ejected
   properly" warning is normal.

`settings_reset.uf2` wipes stored settings (Bluetooth bonds, Studio changes) on
the half it is flashed to; flash the normal image again afterwards.

## Gotchas

- **Flakes only see git-tracked files.** `git add` new files before
  `nix build`; uncommitted edits to tracked files are picked up fine.
- **ZMK Studio overrides the flashed keymap, key by key.** Studio stores each
  individually edited key (and layer reordering) on the keyboard, and those
  entries win over `toucan.keymap`. The symptom after flashing is that most
  keys follow the new keymap while a few keep an old binding. Fix: "Restore
  Stock Settings" in Studio. That needs `&studio_unlock`, so keep it on a layer
  that is certain to be reachable (currently Bloo, layer 4: top row, left
  inner key; Bloo is on while Noom and Navv are both held).
  Building with `CONFIG_ZMK_STUDIO_LOCKING=n` did not remove the unlock prompt
  when tried. `settings_reset.uf2` also clears it but wipes pairings too.
- **The shield hard-codes layer numbers.** `boards/shields/toucan/toucan.dtsi`
  activates layer 4 while the trackpad is touched and switches the trackpad to
  scrolling on layers 1 and 2. Reordering layers in the keymap changes what
  those numbers point at. The keymap's conditional layer (Noom + Navv, i.e.
  layers 2 + 3, turns on layer 4) depends on the same numbering. Because the
  trackpad turns on layer 4, any non-`&trans` key there fires while a finger
  is on the pad.
- **Dependencies are pinned and hash-locked.** To bump one, change its commit
  in `config/west.yml`, set `zephyrDepsHash = ""` in `flake.nix`, run
  `nix build`, and paste the hash from the mismatch error.
- **Do not use zmk-nix's `update` script here.** It blanks any revision in
  `west.yml` that is not written as `<sha>  # <ref>` and mishandles ZMK's
  moving `v0.3` tag. That is why the flake does not expose it.
- **The Nix build differs from the official one in two places**, both because
  nixpkgs has a newer toolchain than ZMK v0.3 (Zephyr 3.5) expects:
  - The right half is built with `CONFIG_NEWLIB_LIBC=y`. The trackpad driver
    calls `tan()`, which the Zephyr SDK provides via picolibc; the nixpkgs ARM
    GCC only offers Zephyr's minimal libc (no libm) or newlib.
  - The left half patches nanopb's generator at build time (`postConfigure` in
    `flake.nix`) to replace `pkg_resources`, which setuptools no longer ships.

  Both should be revisited when ZMK is bumped. If trackpad swipe gestures act
  up on a Nix-built right half, suspect the libc difference first.
- **`src` in `flake.nix` is filtered by file suffix.** A new file type under
  `boards/` or `config/` will be silently left out of the build until its
  suffix is added to that list.
- **Keep `build.yaml` and `flake.nix` in step.** The shields, snippets and
  flags are declared separately in each.
- **Stock keymap oddities.** The ADJ layer contains `&mo TAB` and `&bt LSHFT`,
  which look like typos inherited from upstream. Fix or drop them when
  reworking that layer.
- **Hardware testing is the owner's job.** A successful build does not show
  that a layout or firmware change behaves correctly on the keyboard; say so
  when reporting.

## References

- ZMK docs: https://zmk.dev/docs (keymaps, behaviours, hold-tap, combos)
- beekeeb Toucan docs: https://docs.beekeeb.com/toucan-keyboard/quick-start-keymap-and-firmware
- zmk-nix builders: https://github.com/lilyinstarlight/zmk-nix
