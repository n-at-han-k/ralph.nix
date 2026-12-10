# ralph.nix

## nix run

```bash
# one-time setup, inside the project you want Ralph to work on: writes
# PROMPT_plan.md, PROMPT_build.md, AGENTS.md, IMPLEMENTATION_PLAN.md, specs/
cd ~/code/my-project
nix run github:n-at-han-k/ralph.nix -- init
$EDITOR PROMPT_plan.md   # replace "[project-specific goal]" with your actual goal
$EDITOR specs/overview.md  # write down what you're building

# planning pass: reads specs/*, writes/updates IMPLEMENTATION_PLAN.md, implements nothing
nix run github:n-at-han-k/ralph.nix -- --agent opencode2 plan 1

# build loop: each iteration reads IMPLEMENTATION_PLAN.md, picks one item, implements it,
# runs tests, commits, updates IMPLEMENTATION_PLAN.md, then `git push`es — then repeats
# with a brand new agent session (fresh context)
nix run github:n-at-han-k/ralph.nix -- --agent opencode2 build 10   # stop after 10 iterations
nix run github:n-at-han-k/ralph.nix -- --agent opencode2 build      # unlimited, Ctrl-C to stop
```

The build loop checks for unfinished tasks by searching `IMPLEMENTATION_PLAN.md` for markdown checkboxes, and exits when only `- [x]` remains.

Notify on finish by chaining a command after the loop with `;`:

```bash
nix run github:n-at-han-k/ralph.nix -- --agent opencode2 build; nix run nixpkgs#libnotify -- notify-send "Ralph" "Build finished"
```

Or hear it instead:

```bash
nix run github:n-at-han-k/ralph.nix -- --agent opencode2 build; nix run nixpkgs#espeak-ng -- "Ralph build finished"
```

Or use this repo's bundled `notify` (ding, then voice):

```bash
nix run github:n-at-han-k/ralph.nix -- --agent opencode2 build; nix run github:n-at-han-k/ralph.nix#notify -- "ralph build finished"
```

```bash
# same thing with Claude Code instead of opencode2 — `init claude` writes the
# playbook's own prompt files, which use Claude Code's subagent feature directly
nix run github:n-at-han-k/ralph.nix -- init claude
nix run github:n-at-han-k/ralph.nix -- --agent claude plan 1
nix run github:n-at-han-k/ralph.nix -- --agent claude build 10
```

```bash
# same thing with pi
nix run github:n-at-han-k/ralph.nix -- --agent pi build 10
```

```bash
# any other agent CLI — must read the prompt on stdin and exit when done
nix run github:n-at-han-k/ralph.nix -- --agent-cmd 'codex exec --full-auto' build 10
```

```bash
# just open an agent's normal interactive chat in the current directory — no prompt
# file, no loop, no commits. Useful for talking to the agent directly with the
# pinned nix binary instead of installing it yourself.
nix run github:n-at-han-k/ralph.nix#opencode2
nix run github:n-at-han-k/ralph.nix#claude
nix run github:n-at-han-k/ralph.nix#pi
```

```bash
# register a short alias once, so you don't have to type the full github: url
nix registry add ralph github:n-at-han-k/ralph.nix

# then every command above can drop the full url
nix run ralph -- --agent opencode2 build 10
nix run ralph#opencode2
```

## nix flake init

```bash
mkdir -p ~/code/my-new-project && cd ~/code/my-new-project
nix flake init -t github:n-at-han-k/ralph.nix

# this drops in: flake.nix (devShell with ralph + opencode2), .envrc, .gitignore,
# PROMPT_plan.md, PROMPT_build.md, AGENTS.md, IMPLEMENTATION_PLAN.md, specs/
$EDITOR PROMPT_plan.md   # replace "[project-specific goal]" with your actual goal
$EDITOR specs/overview.md

nix flake lock
direnv allow   # or: nix develop

ralph --agent opencode2 plan 1
ralph --agent opencode2 build 10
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
+         r.opencode2  # or r.claude-code / r.pi, or several
        ];
      };
    };
```

```bash
nix flake lock   # pins the ralph input in this project's flake.lock
nix develop      # your existing shell, now with `ralph` + `opencode2` also on PATH
ralph --agent opencode2 build 10
```

## nix profile

```bash
# install ralph + an agent straight into your user profile — no flake.nix, no
# `nix run`/`nix develop` prefix needed afterwards, just on PATH everywhere
nix profile install github:n-at-han-k/ralph.nix#ralph
nix profile install github:n-at-han-k/ralph.nix#opencode2

cd ~/code/my-project
ralph --agent opencode2 build 10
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
            opencode2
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
ralph --agent opencode2 build 10
```
