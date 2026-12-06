# ralph.nix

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

## Add as a flake input to a project

```bash
# inside the project's own flake.nix, add ralph.nix as an input and re-export its
# app/devShell so the project pins a specific commit (via its own flake.lock)
# instead of re-resolving `github:n-at-han-k/ralph.nix` on every run
cd ~/code/my-project
```

```nix
# flake.nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    ralph.url = "github:n-at-han-k/ralph.nix";
  };

  outputs = { self, nixpkgs, ralph, ... }:
    let system = "x86_64-linux"; in # or aarch64-darwin, aarch64-linux
    {
      apps.${system}.ralph = ralph.apps.${system}.default;
      devShells.${system}.default = ralph.devShells.${system}.default;
    };
}
```

```bash
# lock it in
nix flake lock

# run the build loop from inside the project, using the pinned commit
RALPH_AGENT=opencode nix run .#ralph -- build 10

# or drop into a shell with ralph + all three agents on PATH
nix develop
RALPH_AGENT=opencode ralph build 10
```
