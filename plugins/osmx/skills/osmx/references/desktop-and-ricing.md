# Desktop, Compositor & Ricing

## Compositor & Window Protocol

- `/bin/desktop` (`user/desktop/`) runs automatically on graphical boots when `BI_FB_WIDTH > 0` without serial override (`INIT_SHELL`).
- Windows connect to the `"desktop"` IPC service via `abi/wm.bi` (`WM_*` requests + SHM framebuffers) and render with `lib/gfx.bi` (2D primitives) and `lib/text.bi` (`.osf` bitmap fonts built with `tools/osf.py` in `share/fonts/`).
- Built-in desktop components include login/setup (`session.bi`), PTY terminal (`term.bi`), taskbar/dock/launcher/settings/apps (`apps.bi`, `Appearance`, `Display`, `Network`, `System Monitor`, `File Browser`, `Text Editor`).
- Both `user/desktop/main.bi` and `user/usbinput/main.bi` use adaptive idle polling (`4 ms` active -> `16 ms` idle after 25 idle iterations).

## Appearance & Ricing (`lib/theme.bi`, `user/rice/`)

- **CLI**: `rice [status | presets | apply <preset> | get <key> | set <k> <v>... | list | save <name> | export <path> | import <path> | reload | reset | --test]`
- **Hot reload**: Saving config sends `wm.WM_RELOAD_THEME` to `"desktop"` (`Alt+Shift+R` reloads in place).
- **Presets (`share/themes/*.conf`)**: `dusk`, `catppuccin`, `gruvbox`, `nord`, `tokyo-night`, `dracula`, `rose-pine`, `monochrome`, `solarized-light`, `cyberpunk`.
- **Configurable keys**: `theme.preset`, `color.*`, `window.{opacity,inactive_opacity,radius,border_width,shadow,shadow_size,titlebar,titlebar_height,button_style,button_side}`, `bar.{position,style,height,radius,margin,opacity,show_clock,show_tray,show_wm_badge,show_workspaces,clock_format}`, `layout.{mode,gap_inner,gap_outer,master_pct,workspaces}`, `desktop.{show_icons,show_clock,clock_pos,clock_size}`, `wallpaper.{mode,value,color1..3}`, `font.*`, `term.*`, `cursor.*`.

## Configuration & Disk Persistence Paths

OSMX writes active settings and accounts under `osmx` directories while reading `osmium` legacy paths as fallbacks so existing disks keep working:

| Subsystem | Read Order | Write Targets |
|---|---|---|
| Accounts (`lib/users.bi`) | `/disk/osmx/users`, `/disk/osmium/users`, `/etc/users` | `/etc/users`, `/disk/osmx/users` |
| Config (`lib/config.bi`) | `/disk/osmx/config`, `/disk/osmium/config`, `/etc/osmx/config`, `/etc/osmium/config` | `/etc/osmx/config`, `/disk/osmx/config` |
| Theme (`lib/theme.bi`) | `~/.config/osmx/theme.conf`, `~/.config/osmium/theme.conf`, `/disk/osmx/theme.conf`, `/disk/osmium/theme.conf`, `/etc/osmx/theme.conf`, `/etc/osmium/theme.conf` | `/etc/osmx/theme.conf`, `/disk/osmx/theme.conf`, `~/.config/osmx/theme.conf` |
| Wi-Fi (`lib/wifi.bi`) | `/disk/osmx/wifi.conf`, `/disk/osmium/wifi.conf`, `/etc/osmx/wifi.conf`, `/etc/osmium/wifi.conf` | `/disk/osmx/wifi.conf`, `/etc/osmx/wifi.conf` |
| Mesh (`packages/phosphorus`) | `/disk/osmx/phosphorus.conf`, `/disk/osmium/phosphorus.conf`, `/etc/osmx/phosphorus.conf`, `/etc/osmium/phosphorus.conf` | `/disk/osmx/phosphorus.conf`, `/etc/osmx/phosphorus.conf` |
| Version (`user/osupdate`) | `/etc/osmx/version`, `/etc/osmium/version` | Written by `tools/build.sh` into `initrd` & `esp/{osmx,osmium}/version` |
