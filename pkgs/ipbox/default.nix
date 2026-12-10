{ mkNuApp }:
mkNuApp {
  pname = "ipbox";
  src = ./.;
  bins.ipbox-fetch = "ipbox-fetch.nu";
  bins.ipbox-register = "ipbox-register.nu";
  tests = [ "test.nu" ];
  meta.description = "Build the monthly IP Box evidence package and the per-IP register";
}
