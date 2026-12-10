{
  description = "Ralph loop runner (opencode2 / claude / pi) packaged via numtide/llm-agents.nix";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    systems.url = "github:nix-systems/default";
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.systems.follows = "systems";
    };
  };

  outputs = { self, nixpkgs, systems, llm-agents }:
    let
      eachSystem = nixpkgs.lib.genAttrs (import systems);
      pkgsFor = system: import nixpkgs { inherit system; };
      agentPkgs = system: llm-agents.packages.${system};
    in
    {
      packages = eachSystem (system:
        let
          pkgs = pkgsFor system;
          agents = agentPkgs system;
          plan-complete = pkgs.writeShellApplication {
            name = "plan-complete";
            runtimeInputs = [ pkgs.coreutils pkgs.gnugrep ];
            text = builtins.readFile ./plan-complete.sh;
          };
          notify = pkgs.writeShellApplication {
            name = "notify";
            runtimeInputs = [ pkgs.espeak-ng pkgs.pulseaudio ];
            text = builtins.replaceStrings
              [ "@SOUND_THEME@" ]
              [ "${pkgs.sound-theme-freedesktop}" ]
              (builtins.readFile ./notify.sh);
          };
          ralph = pkgs.symlinkJoin {
            name = "ralph";
            paths = [
              (pkgs.writeShellApplication {
                name = "ralph";
                runtimeInputs = [ pkgs.git pkgs.coreutils pkgs.tmux ];
                # `ralph init` copies prompt/plan scaffolding from these two store paths,
                # baked in at build time so it works regardless of invocation cwd.
                text = builtins.replaceStrings
                  [ "@TEMPLATE_DIR@" "@PLAYBOOK_FILES_DIR@" ]
                  [ (toString ./template) (toString ./ralph-playbook/files) ]
                  (builtins.readFile ./ralph.sh);
              })
              plan-complete
            ];
          };
        in
        {
          default = ralph;
          ralph = ralph;
          inherit plan-complete notify;
          # Convenience re-exports so you can `nix run` agents from this flake.
          inherit (agents) pi;
          opencode = agents.opencode2;
          opencode2 = agents.opencode2;
          claude-code = agents.claude-code;
          claude = agents.claude-code;
        });

      checks = eachSystem (system:
        let
          pkgs = pkgsFor system;
          plan-complete = self.packages.${system}.plan-complete;
        in
        {
          plan-complete = pkgs.runCommand "plan-complete-test" { } ''
            bash ${./plan-complete-test.sh} ${plan-complete}/bin/plan-complete
            touch $out
          '';
        });

      # Dev shell with the loop script + selected agents available.
      # Usage:
      #   nix develop ~/src/ralph.nix            # opencode2 + claude-code + pi + ralph
      #   nix develop ~/src/ralph.nix#opencode2  # just opencode2 + ralph
      devShells = eachSystem (system:
        let
          pkgs = pkgsFor system;
          agents = agentPkgs system;
          ralph = self.packages.${system}.ralph;
          mkShell = name: extra: pkgs.mkShell {
            inherit name;
            packages = [ ralph pkgs.git pkgs.nodejs pkgs.tmux ] ++ extra;
            shellHook = ''
              echo "ralph: loop runner available (ralph plan|build [max])"
              echo "agents on PATH: $(command -v opencode2 >/dev/null 2>&1 && printf 'opencode2 ')$(command -v claude >/dev/null 2>&1 && printf 'claude ')$(command -v pi >/dev/null 2>&1 && printf 'pi ')"
            '';
          };
        in
        {
          default = mkShell "ralph" [ agents.opencode2 agents.claude-code agents.pi ];
          opencode = mkShell "ralph-opencode" [ agents.opencode2 ];
          opencode2 = mkShell "ralph-opencode2" [ agents.opencode2 ];
          claude = mkShell "ralph-claude" [ agents.claude-code ];
          pi = mkShell "ralph-pi" [ agents.pi ];
        });

      apps = eachSystem (system:
        let
          pkgs = pkgsFor system;
          agents = agentPkgs system;
          mkApp = pkg: bin: {
            type = "app";
            program = "${pkg}/bin/${bin}";
          };
        in
        {
          default = {
            type = "app";
            program = "${self.packages.${system}.ralph}/bin/ralph";
          };
          ralph = self.apps.${system}.default;
          notify = mkApp self.packages.${system}.notify "notify";
          opencode = mkApp agents.opencode2 "opencode2";
          opencode2 = mkApp agents.opencode2 "opencode2";
          claude = mkApp agents.claude-code "claude";
          claude-code = mkApp agents.claude-code "claude";
          pi = mkApp agents.pi "pi";
        });

      templates = {
        default = {
          path = ./template;
          description = "Ralph loop devShell (opencode2/claude/pi) + prompt templates";
        };
        ralph = self.templates.default;
      };
    };
}
