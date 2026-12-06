# ralph.nix

## nix run

```bash
# one-time setup, inside the project you want Ralph to work on
cd ~/code/my-project
mkdir -p specs
cp ~/src/ralph.nix/prompts/PROMPT_plan.md .
cp ~/src/ralph.nix/prompts/PROMPT_build.md .
cp ~/src/ralph.nix/ralph-playbook/files/AGENTS.md .
cp ~/src/ralph.nix/ralph-playbook/files/IMPLEMENTATION_PLAN.md .
$EDITOR PROMPT_plan.md   # replace "[project-specific goal]" with your actual goal
$EDITOR specs/overview.md  # write down what you're building

# planning pass: reads specs/*, writes/updates IMPLEMENTATION_PLAN.md, implements nothing
RALPH_AGENT=opencode nix run github:n-at-han-k/ralph.nix -- plan 1

# build loop: each iteration reads IMPLEMENTATION_PLAN.md, picks one item, implements it,
# runs tests, commits, updates IMPLEMENTATION_PLAN.md, then `git push`es — then repeats
# with a brand new agent session (fresh context)
RALPH_AGENT=opencode nix run github:n-at-han-k/ralph.nix -- build 10   # stop after 10 iterations
RALPH_AGENT=opencode nix run github:n-at-han-k/ralph.nix -- build      # unlimited, Ctrl-C to stop
```

```bash
# same thing with Claude Code instead of opencode — use the playbook's own prompt
# files here, not prompts/, since they use Claude Code's subagent feature directly
cp ~/src/ralph.nix/ralph-playbook/files/PROMPT_plan.md .
cp ~/src/ralph.nix/ralph-playbook/files/PROMPT_build.md .
RALPH_AGENT=claude nix run github:n-at-han-k/ralph.nix -- plan 1
RALPH_AGENT=claude nix run github:n-at-han-k/ralph.nix -- build 10
```

```bash
# same thing with pi
RALPH_AGENT=pi nix run github:n-at-han-k/ralph.nix -- build 10
```

```bash
# any other agent CLI — must read the prompt on stdin and exit when done
RALPH_AGENT_CMD='codex exec --full-auto' nix run github:n-at-han-k/ralph.nix -- build 10
```

```bash
# just open an agent's normal interactive chat in the current directory — no prompt
# file, no loop, no commits. Useful for talking to the agent directly with the
# pinned nix binary instead of installing it yourself.
nix run github:n-at-han-k/ralph.nix#opencode
nix run github:n-at-han-k/ralph.nix#claude
nix run github:n-at-han-k/ralph.nix#pi
```

```bash
# register a short alias once, so you don't have to type the full github: url
nix registry add ralph github:n-at-han-k/ralph.nix

# then every command above can drop the full url
RALPH_AGENT=opencode nix run ralph -- build 10
nix run ralph#opencode
```

## nix flake init

```bash
mkdir -p ~/code/my-new-project && cd ~/code/my-new-project
nix flake init -t github:n-at-han-k/ralph.nix

# this drops in: flake.nix (devShell with ralph + opencode), .envrc, .gitignore,
# PROMPT_plan.md, PROMPT_build.md, AGENTS.md, IMPLEMENTATION_PLAN.md, specs/
$EDITOR PROMPT_plan.md   # replace "[project-specific goal]" with your actual goal
$EDITOR specs/overview.md

nix flake lock
direnv allow   # or: nix develop

RALPH_AGENT=opencode ralph plan 1
RALPH_AGENT=opencode ralph build 10
```

## flake devshell

Most projects already have their own `devShells.default` with their own packages. Add
`ralph` and an agent to that list — don't replace it.

```diff
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
+   ralph.url = "github:n-at-han-k/ralph.nix";
  };

- outputs = { self, nixpkgs, ... }:
+ outputs = { self, nixpkgs, ralph, ... }:
    let
      system = "x86_64-linux"; # or aarch64-darwin, aarch64-linux
      pkgs = nixpkgs.legacyPackages.${system};
+     r = ralph.packages.${system};
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        packages = [
          pkgs.nodejs
          pkgs.postgresql
+         r.ralph
+         r.opencode  # or r.claude-code / r.pi, or several
        ];
      };
    };
```

```bash
nix flake lock   # pins the ralph input in this project's flake.lock
nix develop      # your existing shell, now with `ralph` + `opencode` also on PATH
RALPH_AGENT=opencode ralph build 10
```

## nix profile

```bash
# install ralph + an agent straight into your user profile — no flake.nix, no
# `nix run`/`nix develop` prefix needed afterwards, just on PATH everywhere
nix profile install github:n-at-han-k/ralph.nix#ralph
nix profile install github:n-at-han-k/ralph.nix#opencode

cd ~/code/my-project
RALPH_AGENT=opencode ralph build 10
```

```bash
# list what you installed, upgrade later
nix profile list
nix profile upgrade --all
```

## home-manager

```nix
# flake.nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    ralph.url = "github:n-at-han-k/ralph.nix";
  };

  outputs = { nixpkgs, home-manager, ralph, ... }:
    let system = "x86_64-linux"; in # or aarch64-darwin, aarch64-linux
    {
      homeConfigurations.nathan = home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgs.legacyPackages.${system};
        modules = [{
          home.packages = with ralph.packages.${system}; [
            ralph
            opencode
            claude-code
            pi
          ];
        }];
      };
    };
}
```

```bash
home-manager switch --flake .#nathan

cd ~/code/my-project
RALPH_AGENT=opencode ralph build 10
```
