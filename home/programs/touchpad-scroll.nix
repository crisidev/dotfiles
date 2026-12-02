{
  pkgs,
  lib,
  config,
  ...
}:
let
  factor = config.gnome.touchpadScrollFactor;
  fastFactor = config.gnome.touchpadScrollFastFactor;

  # GNOME has no touchpad scroll speed setting. This shim, preloaded into
  # gnome-shell, scales the finger-scroll amounts mutter reads from libinput
  # (see files/touchpad-scroll.c).
  shim = pkgs.stdenv.mkDerivation {
    pname = "touchpad-scroll";
    version = "1";
    src = ../files/touchpad-scroll.c;
    dontUnpack = true;

    nativeBuildInputs = [ pkgs.patchelf ];

    buildPhase = ''
      runHook preBuild
      $CC -shared -fPIC -O2 -Wall -Wextra -o libtouchpad-scroll.so $src
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm755 libtouchpad-scroll.so $out/lib/libtouchpad-scroll.so
      runHook postInstall
    '';

    # It's loaded into Ubuntu's gnome-shell, before its own libraries: with a
    # RUNPATH into the store, the loader would take nix's glibc for it and
    # then for the whole shell, against Ubuntu's ld.so. Without one, it binds
    # to the system libc like everything else there.
    dontPatchELF = true;
    postFixup = ''
      patchelf --remove-rpath $out/lib/libtouchpad-scroll.so
    '';
  };
in
{
  options.gnome.touchpadScrollFactor = lib.mkOption {
    type = lib.types.nullOr (lib.types.numbers.between 0.05 10);
    default = null;
    example = 0.5;
    description = ''
      Speed of two-finger touchpad scrolling, as a multiple of GNOME's
      (0.5 halves it): for slow, precise movements when
      touchpadScrollFastFactor is set, for all of them otherwise. Mouse wheels
      are unaffected. Takes effect at the next login. null leaves gnome-shell
      alone.
    '';
  };

  options.gnome.touchpadScrollFastFactor = lib.mkOption {
    type = lib.types.nullOr (lib.types.numbers.between 0.05 10);
    default = null;
    example = 1.0;
    description = ''
      Speed of fast two-finger flicks, as on macOS, where the distance grows
      with the speed of the fingers. The factor rises smoothly from
      touchpadScrollFactor at about 25 mm/s of finger travel to this one at
      about 200 mm/s. null keeps touchpadScrollFactor at every speed.
    '';
  };

  config = lib.mkIf (factor != null) {
    # On the template, so it covers whichever session mode starts the shell
    # (Ubuntu's is org.gnome.Shell@ubuntu). If the shell ever fails to start
    # because of it: log in on a text console, delete this file and run
    # `systemctl --user daemon-reload`.
    xdg.configFile."systemd/user/org.gnome.Shell@.service.d/touchpad-scroll.conf".text = ''
      [Service]
      Environment=LD_PRELOAD=${shim}/lib/libtouchpad-scroll.so
      Environment=TOUCHPAD_SCROLL_FACTOR=${toString factor}
    ''
    + lib.optionalString (fastFactor != null) ''
      Environment=TOUCHPAD_SCROLL_FAST_FACTOR=${toString fastFactor}
    '';
  };
}
