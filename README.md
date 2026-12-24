# Nix Flakes for Unpackaged Tools

A small collection of self-contained Nix flakes for applications and tools that are
not available in [nixpkgs](https://github.com/NixOS/nixpkgs). Each tool lives in its
own directory and is exposed from the root [`flake.nix`](flake.nix) as a
package, overlay entry, and—when it makes sense—a NixOS module and/or a Home
Manager module.

## Contents

| Tool | Version | License | Platforms | Outputs |
| --- | --- | --- | --- | --- |
| [Free Download Manager](free-download-manager/) | 6.37.0.7199 | Unfree (proprietary freeware) | `x86_64-linux` | `packages.free-download-manager`, `nixosModules.free-download-manager`, `homeModules.free-download-manager` |

More tools will be added here as their own directories.

## Repository layout

```text
.
├── flake.nix                  # Root flake: packages, modules, overlay, checks
├── flake.lock
├── README.md
└── free-download-manager/
    ├── package.nix            # Upstream binary package derivation
    ├── module.nix             # NixOS module (programs.free-download-manager)
    ├── home-module.nix        # Home Manager module (programs.free-download-manager)
    ├── free-download-manager.desktop
    ├── org.freedownloadmanager.manager.metainfo.xml
    └── README.md
```

Tools are kept in their own folders with no shared mutable package list. The root
flake explicitly lists and re-exports each tool's package, overlay entry, and
NixOS module; adding a tool means adding its folder and wiring it into
`flake.nix` (see [Adding a new tool](#adding-a-new-tool)).

## Quick start

All examples use `.<output>` from a checkout of this repository. Replace `.`
with `github:lokaimoma/nix-flakes` when using the published repository.

```bash
# Build and run Free Download Manager directly
nix build .#free-download-manager
./result/bin/free-download-manager

# Or without a local build
nix run .#free-download-manager

# Install into your user profile (provides `fdm` and `free-download-manager`)
nix profile install .#free-download-manager

# Validate the repository outputs
nix flake check
```

> **Unfree software:** Free Download Manager is proprietary freeware. The root
> flake enables unfree packages for its own package outputs so the commands
> above work out of the box. If you use the overlay or NixOS module with your own
> `nixpkgs` instance, you must allow unfree packages there, for example:
>
> ```nix
> nixpkgs.config.allowUnfree = true;
> ```

## NixOS module

Each configurable tool can expose a NixOS module. For Free Download Manager the
module is available as `nixosModules.free-download-manager` (also the default
module output).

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

### Module conventions

The same options are available in both the NixOS module
(`nixosModules.<tool>`) and the Home Manager module (`homeModules.<tool>`):

| Option | Purpose |
| --- | --- |
| `programs.<tool>.enable` | Enable the tool and add its package to `environment.systemPackages`. |
| `programs.<tool>.package` | Override the package used by the module. |
| `programs.<tool>.settings` | Structured settings, rendered to the tool's config file. |
| `programs.<tool>.config` | Raw config contents (string) or a Nix path literal to a config file, for formats that do not map cleanly to an attrset. Mutually exclusive with `settings`. |

Generated configuration is installed under `/etc` for NixOS modules (and
linked into the user's config directory by the package launcher where the
application requires a writable per-user location). Home Manager modules write
user configuration through `xdg.dataFile` / `xdg.configFile` directly. See each
tool's README for exact behavior and caveats.

## Home Manager module

For Home Manager, import the module and enable the program:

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

When `settings` or `config` is set, the Home Manager module installs
`$XDG_DATA_HOME/Softdeluxe/Free Download Manager/settings.ini` as a read-only
symlink to the generated store file.

## Using the overlay or package output in a NixOS configuration

If you prefer not to use the module:

```nix
{
  inputs.nix-flakes.url = "github:lokaimoma/nix-flakes";

  outputs = { nixpkgs, nix-flakes, ... }: {
    nixosConfigurations.my-host = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ({ pkgs, ... }: {
          nixpkgs.config.allowUnfree = true;
          nixpkgs.overlays = [ nix-flakes.overlays.default ];
          environment.systemPackages = [ pkgs.free-download-manager ];
        })
      ];
    };
  };
}
```

Or reference the package directly inside a NixOS module:

```nix
({ pkgs, ... }: {
  nixpkgs.config.allowUnfree = true;
  environment.systemPackages = [
    nix-flakes.packages.${pkgs.stdenv.hostPlatform.system}.free-download-manager
  ];
})
```

## Adding a new tool

1. Create a new directory named after the package (kebab-case), for example
   `my-tool/`.
2. Add `my-tool/package.nix` as a `callPackage`-compatible derivation:
   - Pin an immutable upstream URL and verify the hash; avoid moving `/latest/`
     URLs.
   - Use `autoPatchelfHook` for prebuilt Linux binaries and wrap runtime
     environment variables (Qt/GTK paths, bundled plugins, helper tools).
   - Install desktop entry, icon, metainfo, and a `meta` block with the real
     license and supported platforms.
3. If the tool has user-facing configuration, add NixOS and/or Home Manager
   modules (`my-tool/module.nix`, `my-tool/home-module.nix`) exposing
   `programs.my-tool` with `enable`, `package`, `settings`, and/or `config`,
   following the conventions above.
4. Wire the tool into the root `flake.nix`:
   - `packages.<system>.my-tool` and `packages.<system>.default` if it should be
     the default package
   - `overlays.default`
   - `nixosModules.my-tool` and/or `homeModules.my-tool` when modules exist
   - `checks.<system>.my-tool`
5. Add `my-tool/README.md` documenting usage, module options, limitations, and
   license/proprietary notes.
6. Verify from the repository root:

   ```bash
   nix flake check
   nix build .#my-tool
   nix flake show
   ```

   Smoke-test the built program in an isolated temporary `HOME` where possible,
   and test module evaluation with settings both set and unset.

## Packaging guidelines

- **Reproducibility:** use versioned upstream URLs plus hashes. Run
  `nix flake lock` and commit `flake.lock` when inputs change.
- **Unfree/proprietary tools:** keep `meta.license` accurate; the root flake
  allows unfree for its own outputs, and documentation must note the dependency
  on `nixpkgs.config.allowUnfree` when consumed through an overlay or module.
- **Runtime isolation:** wrap prebuilt applications instead of relying on
  global library paths or `/usr`. Include required helper binaries in `PATH`.
- **Module safety:** prefer declarative read-only config in `/etc` over editing
  user state in the Nix store; document when an application mutates its own
  config or keeps settings in a database.

## License

Each packaged application keeps its own upstream license. The Nix expressions in
this repository are provided for packaging and integration; using an unfree
package requires you to comply with that application's license.
