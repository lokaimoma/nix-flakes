{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.free-download-manager;
  settingsFormat = pkgs.formats.ini { };

  settingsValue =
    if cfg.config != null then
      if builtins.isPath cfg.config then cfg.config else pkgs.writeText "free-download-manager-settings.ini" cfg.config
    else
      settingsFormat.generate "free-download-manager-settings.ini" cfg.settings;

  hasSettings = cfg.config != null || cfg.settings != { };
in
{
  options.programs.free-download-manager = {
    enable = lib.mkEnableOption "Free Download Manager";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ./package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ./package.nix { }";
      description = "Free Download Manager package to use.";
    };

    settings = lib.mkOption {
      type = settingsFormat.type;
      default = { };
      example = lib.literalExpression ''
        {
          General = {
            theme = "dark";
            closeButtonHidesApp = true;
            showSupportTheProjectButton = false;
          };
        }
      '';
      description = ''
        Declarative contents of Free Download Manager's `settings.ini`, as an
        attribute set of INI sections. The generated file is exposed read-only
        via `/etc/free-download-manager/settings.ini` and linked into the user's
        FDM data directory when FDM starts.

        Note that FDM stores most download/network settings in `db.sqlite`; this
        option only covers the INI-backed UI/general preferences.
      '';
    };

    config = lib.mkOption {
      type = lib.types.nullOr (lib.types.either lib.types.path lib.types.lines);
      default = null;
      example = lib.literalExpression "./free-download-manager-settings.ini";
      description = ''
        Raw contents of Free Download Manager's `settings.ini`, or a Nix path
        literal pointing to a file containing them (for example
        `./free-download-manager-settings.ini`). Strings are written verbatim
        as file contents. Mutually exclusive with
        {option}`programs.free-download-manager.settings`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = !(cfg.config != null && cfg.settings != { });
        message = "programs.free-download-manager: `config` and `settings` are mutually exclusive.";
      }
    ];

    environment.systemPackages = [ cfg.package ];

    environment.etc = lib.mkIf hasSettings {
      "free-download-manager/settings.ini".source = settingsValue;
    };
  };
}
