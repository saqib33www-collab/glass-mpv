# glass-mpv

English build (v1.9.34) of the [akFace/mpv.config](https://github.com/akFace/mpv.config) **modern_glass** configuration for [mpv](https://mpv.io/): ModernZ glass UI, English right-click menu, Lua scripts, theme presets, and Anime4K / ArtCNN / CuNNy / FSRCNNX shaders.

This repository holds the complete contents of `~/.config/mpv`, so it can be versioned, synced, or restored on another Linux machine.

## Install

Back up any existing config first, then clone into mpv's config directory:

```bash
mv ~/.config/mpv ~/.config/mpv.bak
git clone https://github.com/saqib33www-collab/glass-mpv.git ~/.config/mpv
```

Or try it without touching your current config:

```bash
git clone https://github.com/saqib33www-collab/glass-mpv.git
mpv --config-dir=./glass-mpv /path/to/video.mkv
```

## Customizing

- `custom-opts.conf`: uncomment `include = "~~/custom-opts.conf"` in `mpv.conf`, then put your own mpv options there so updates don't overwrite them.
- `custom-input.conf`: add your own keybindings/menu entries, then use right-click → Tools → Merge Custom Shortcuts/Menus.
- Right-click → Tools → Theme Switching switches between the presets in `switch-opts/`.

Upstream documentation: [mpvconfig.github.io/docs/en](https://mpvconfig.github.io/docs/en)
