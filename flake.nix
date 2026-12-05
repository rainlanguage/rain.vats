{
  description = "Flake for development workflows.";

  inputs = {
    rainix.url = "github:rainlanguage/rainix";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    { flake-utils, rainix, ... }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = rainix.pkgs.${system};
      in
      {
        packages = {
          isin-oracle = pkgs.rustPlatform.buildRustPackage {
            pname = "isin-oracle";
            version = "0.1.0";
            src = ./test/oracle;
            cargoLock.lockFile = ./test/oracle/Cargo.lock;
          };
        }
        // rainix.packages.${system};
        devShells = rainix.devShells.${system};
      }
    );
}
