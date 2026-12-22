{
  description = "an input remapper with all the tools i need";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {

      packages.${system}.default = pkgs.stdenv.mkDerivation {
        pname = "all-in-remapper";
        version = "0.0.1";
        src = ./.;

        nativeBuildInputs = [ pkgs.zig pkgs.zls pkgs.zig.hook pkgs.pkg-config ];
        buildInputs = [ pkgs.libevdev ];
      };

      devShells.${system}.default = pkgs.mkShell {
        nativeBuildInputs = [ pkgs.zig pkgs.zls pkgs.zig.hook pkgs.pkg-config ];
        buildInputs = [ pkgs.libevdev ];
      };
    };
}
