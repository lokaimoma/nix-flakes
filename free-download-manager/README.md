# Free Download Manager

[Free Download Manager](https://www.freedownloadmanager.org/) (FDM) is a
proprietary download accelerator and organizer with HTTP/HTTPS, BitTorrent, and
magnet support. Upstream ships an x86_64 Linux `.deb` (and an experimental
`.rpm`) but does not provide a nixpkgs package.

This directory contains:

- `package.nix` — extracts the official `.deb` (version 6.37.0.7199), patches its
  bundled Qt 6 runtime with `autoPatchelfHook`, wraps the launcher, and removes
  the unused external-database SQL plugins.
- `module.nix` — NixOS module `programs.free-download-manager`.
- `home-module.nix` — Home Manager module `programs.free-download-manager`.
- `free-download-manager.desktop`, `org.freedownloadmanager.manager.metainfo.xml`
  — desktop integration assets.

## Package usage

Run these commands from the repository root:

```bash
# Run directly
nix run .#free-download-manager

# Build and inspect
nix build .#free-download-manager
./result/bin/free-download-manager

# Install into the user profile
nix profile install .#free-download-manager
```

The package installs both `free-download-manager` and the `fdm` alias, a
desktop entry with a "Start Hidden in Tray" action, a hicolor icon, and
AppStream metadata. `ffmpeg`, `bubblewrap`, and `xdg-utils` are placed on the
wrapped application's `PATH`; no system Qt 6 installation is required because
FDM ships its own Qt runtime.

### Unfree and platform requirements

- FDM is **unfree** (`meta.license = lib.licenses.unfree`). The root flake's
  package output enables unfree packages for you; when using the overlay or
  NixOS module with your own `nixpkgs`, allow unfree in your configuration
  (`nixpkgs.config.allowUnfree = true;` or a predicate for
  `free-download-manager`).
- Upstream only publishes **x86_64** Linux binaries, so the package is
  available on `x86_64-linux` only.
- FDM's built-in updater cannot modify the Nix store. Update the flake input
  and rebuild instead.

## NixOS module

Add the module through your system flake:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nix-flakes.url = "github:lokaimoma/nix-flakes";
  };

  outputs = { nixpkgs, nix-flakes, ... }: {
    nixosConfigurations.my-host = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./configuration.nix
        nix-flakes.nixosModules.free-download-manager
        {
          nixpkgs.config.allowUnfree = true;

          programs.free-download-manager = {
            enable = true;
            settings.General = {
              theme = "dark";
              closeButtonHidesApp = true;
              showSupportTheProjectButton = false;
            };
          };
        }
      ];
    };
  };
}
```

### Home Manager module

For a Home Manager configuration, import `homeModules.free-download-manager`
and enable the program:

```nix
{
  imports = [
    inputs.nix-flakes.homeModules.free-download-manager
  ];

  programs.free-download-manager = {
    enable = true;
    settings.General = {
      theme = "dark";
      closeButtonHidesApp = true;
      showSupportTheProjectButton = false;
    };
  };
}
```

When `settings` or `config` is set, the Home Manager module writes a read-only
symlink via `xdg.dataFile` to
`$XDG_DATA_HOME/Softdeluxe/Free Download Manager/settings.ini`. Removing the
options lets Home Manager remove its managed symlink on activation.

### Options

The same options exist on both the NixOS and Home Manager modules:

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `programs.free-download-manager.enable` | bool | `false` | Add FDM to `environment.systemPackages`. |
| `programs.free-download-manager.package` | package | `pkgs.callPackage ./package.nix {}` | Package to use. |
| `programs.free-download-manager.settings` | INI attrset | `{}` | Declarative `settings.ini` sections (for example `General = { theme = "dark"; }`). |
| `programs.free-download-manager.config` | path literal or string | `null` | Raw `settings.ini` contents (strings are written verbatim), or a Nix path literal to an INI file (for example `./settings.ini`). Mutually exclusive with `settings`. |

When `settings` or `config` is set, the NixOS module installs
`/etc/free-download-manager/settings.ini`. On launch, the `free-download-manager`
wrapper links that read-only file to
`$XDG_DATA_HOME/Softdeluxe/Free Download Manager/settings.ini`
(`~/.local/share/Softdeluxe/Free Download Manager/settings.ini` by default),
backing up an existing regular file to `settings.ini.bak` first.

`FDM_SYSTEM_CONFIG` can point the wrapper at a different system config file
(useful for testing).

#### Configuration caveats

- FDM stores most download, network, and proxy settings in its
  `db.sqlite` database, not in `settings.ini`. `settings` and `config` manage the
  INI-backed general/UI preferences only.
- With declarative settings enabled, `settings.ini` is read-only, so changes
  made to those preferences from FDM's GUI will not persist across restarts
  (FDM continues to run normally). Remove `settings`/`config` or edit your Nix
  configuration to change them.
- When removing `settings`/`config` from a NixOS module configuration, also
  remove the user symlink
  `$XDG_DATA_HOME/Softdeluxe/Free Download Manager/settings.ini` (and
  optionally restore `settings.ini.bak`) so FDM can resume writing its own
  mutable `settings.ini`. The wrapper only creates/updates the symlink while
  `/etc/free-download-manager/settings.ini` exists and does not delete stale
  links. The Home Manager module manages this symlink through `xdg.dataFile`,
  so removing the options removes it automatically on activation.
- Pass file paths to `config` as Nix path literals (for example
  `./free-download-manager-settings.ini`). A plain string is treated as the
  literal contents of `settings.ini`, not as a path.
- FDM creates its own autostart entry, MIME associations, and browser
  native-messaging manifests under `$HOME` when it starts. Those runtime files
  are not managed by this module. The generated autostart entry points directly
  at FDM's bundled binary (upstream behavior); launch FDM once through the
  wrapper or desktop entry so declarative settings are linked, and prefer the
  desktop entry when `ffmpeg`/`bubblewrap`/`xdg-utils` integration is needed.
- For browser integration, install the official FDM extension in your browser;
  FDM registers its `wenativehost` manifest on first launch. The bundled
  `wenativehost` is patched with its runtime dependencies and launches directly.

## Verification

The package has been built and smoke-tested on `x86_64-linux` with an isolated
`HOME` and offscreen Qt platform:

```bash
nix build .#free-download-manager
HOME=/tmp/fdm-test-home QT_QPA_PLATFORM=offscreen \
  timeout 10s ./result/bin/free-download-manager --hidden
```

The application starts, creates its data directory and sqlite database, and
keeps running until the 10-second timeout terminates it (`exit 124` from
`timeout`). `autoPatchelfHook` reports zero unresolved shared-library
dependencies, `ldd` reports no missing libraries, and the bundled
`wenativehost` executes directly. Wrapper settings linking and backup behavior
were verified with temporary directories and `FDM_SYSTEM_CONFIG`.
