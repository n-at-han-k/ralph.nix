{
  description = "Ralph loop devShell (opencode2/claude/pi via numtide/llm-agents.nix)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    systems.url = "github:nix-systems/default";
    ralph = {
      url = "github:n-at-han-k/ralph.nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.systems.follows = "systems";
    };
  };

  outputs = { self, nixpkgs, systems, ralph, ... }:
    let
      eachSystem = nixpkgs.lib.genAttrs (import systems);
    in
    {
      devShells = eachSystem (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          r = ralph.packages.${system};
        in
        {
          default = pkgs.mkShell {
            packages = [
              pkgs.git
              r.ralph
              r.opencode2
              # r.claude-code
              # r.pi
            ];
          };
        });
    };
}
