# ralph.nix

Small Nix flake that packages an **agent-agnostic Ralph loop** runner, with AI coding
agents from [numtide/llm-agents.nix](https://github.com/numtide/llm-agents.nix)
(`opencode`, `claude-code`, `pi`) available as optional convenience presets — not as
a built-in default. The loop itself doesn't know or care which agent you run; it just
needs a command that reads a prompt and runs non-interactively to completion, exactly
like the playbook's own core loop (`while :; do cat PROMPT.md | <your-agent>; done`).

## What this repo's Ralph Playbook recommends

Source studied: [`ClaytonFarr/ralph-playbook`](https://github.com/ClaytonFarr/ralph-playbook) (local copy in `/home/nathan/src/ralph-playbook`).

The playbook's recommendation for a Ralph loop is intentionally minimal:

1. **Two modes, two prompt files, one loop.**
   - `PROMPT_plan.md` = planning/gap-analysis mode (updates `IMPLEMENTATION_PLAN.md`, no implementation).
   - `PROMPT_build.md` = building mode (pick one task from plan, implement, validate, commit, update plan).
   - The loop is the same mechanism; only the prompt changes.
2. **One task per iteration, fresh context each iteration.**
   - Each loop iteration starts a new agent session (clean context window).
   - State persists in files/git (`specs/*`, `IMPLEMENTATION_PLAN.md`, `AGENTS.md`, source code), not in chat context.
3. **Run the agent headlessly/non-interactively.**
   - The playbook's `files/loop.sh` uses Claude Code:
     ```bash
     cat "$PROMPT_FILE" | claude -p \
       --dangerously-skip-permissions \
       --output-format=stream-json \
       --model opus \
       --verbose
     ```
   - After each iteration it `git push`es the current branch, then starts the next iteration.
4. **Simple loop control.**
   - `./loop.sh` / `./loop.sh build` = build mode, unlimited.
   - `./loop.sh plan` = plan mode, unlimited.
   - Optional numeric arg caps iterations (`./loop.sh plan 5`, `./loop.sh 20`).
5. **Backpressure + guardrails live outside the loop.**
   - Tests/lint/build commands are documented in `AGENTS.md` and enforced by prompt instructions.
   - The prompt tells the agent to study specs/plan, pick one task, validate, update plan, commit.

The README also notes the same pattern works with other CLIs (e.g. `amp`, `codex`, `opencode`).

## Agent-agnostic by design

`ralph.sh` never picks an agent for you — there is no default. It errors out until you
set one of:

- `RALPH_AGENT_CMD=<full command>` — the **primary, truly agnostic interface**. Any
  headless CLI that reads a prompt on stdin and exits works, including agents this
  flake has never heard of (`amp`, `codex`, etc. — see the playbook's own note that
  "the same approach can be used with other CLIs").
- `RALPH_AGENT=opencode|claude|pi` — three bundled convenience presets wired to the
  actual flag syntax of those llm-agents.nix packages (see "Preset flag reference"
  below). These exist for convenience only; none is privileged as "the" Ralph agent,
  matching the playbook's own stance that Claude Code was just Geoff's original choice,
  not a requirement of the technique.

### Prompt files are not fully agent-neutral upstream — use `prompts/` for non-Claude agents

The playbook's `files/PROMPT_build.md` and `files/PROMPT_plan.md` instruct the agent to
use "Sonnet subagents" / "Opus subagents" (Claude Code's Task-tool subagent feature,
plus its model-tier naming) and say "Ultrathink" (a Claude-specific extended-thinking
trigger). Those are real Claude Code features, not generic instructions — reusing the
files verbatim with `RALPH_AGENT=opencode|pi` would reference a subagent mechanism and
model names those tools don't have.

This repo ships `prompts/PROMPT_plan.md` and `prompts/PROMPT_build.md`: the same
structure, numbering, and intent as upstream, with those Claude-specific references
generalized ("parallel sub-tasks/subagents if your tool supports them", "your most
capable reasoning mode/model"). Use these with `opencode`/`pi`/custom agents; use the
playbook's originals (in the `ralph-playbook` submodule's `files/`) when running
`RALPH_AGENT=claude`, since Claude Code can actually use the parallelism they describe.

### Preset flag reference

| | claude | opencode | pi |
|---|---|---|---|
| headless flag | `-p` (prompt via stdin) | `run` subcommand (prompt as arg) | `-p`/`--print` (prompt as arg) |
| skip tool-call confirmation | `--dangerously-skip-permissions` | `--auto` | none found — pi's tool access is allow/deny-listed (`--tools`/`--exclude-tools`), not confirmed per-call; `--approve/-a` only trusts local AGENTS.md/config files |
| model select | `--model` | `--model provider/model` | `--model` |
| structured output | `--output-format stream-json --verbose` (playbook default) | `--format json` | `--mode json\|rpc` (not wired by this flake's preset; use `RALPH_AGENT_CMD` if you need it) |

If pi ever blocks on an interactive confirmation despite `-p`, that's the one cell in
this table that's unverified — check `pi --help` for your installed version.

## Usage

### Start an agent in any project (`nix run`)

From another project directory, run the agent directly (the flake re-exports agents from `llm-agents.nix`):

```bash
# start opencode in the current project
nix run ~/src/ralph.nix#opencode

# start claude code
nix run ~/src/ralph.nix#claude

# start pi
nix run ~/src/ralph.nix#pi

# pass args through to the agent
nix run ~/src/ralph.nix#opencode -- --help
nix run ~/src/ralph.nix#claude -- --help
```

### Run the Ralph loop

From a project that contains `PROMPT_plan.md` and `PROMPT_build.md`. Copy these from
`prompts/` in this repo if using `opencode`/`pi`/a custom agent, or from the
`ralph-playbook` submodule's `files/` if using `RALPH_AGENT=claude` (see "Prompt files
are not fully agent-neutral upstream" above). An agent must always be selected — there
is no default:

```bash
# run the loop directly (RALPH_AGENT is required; no implicit default)
RALPH_AGENT=opencode nix run ~/src/ralph.nix -- plan
RALPH_AGENT=opencode nix run ~/src/ralph.nix -- build 10
RALPH_AGENT=claude nix run ~/src/ralph.nix -- plan 1

# or enter a shell with ralph + all agents
nix develop ~/src/ralph.nix

# plan mode (unlimited)
RALPH_AGENT=opencode ralph plan

# build mode, max 10 iterations
RALPH_AGENT=opencode ralph build 10

# use Claude Code instead
RALPH_AGENT=claude RALPH_MODEL=opus ralph build 5

# use pi
RALPH_AGENT=pi ralph plan 1

# fully custom command (prompt is piped to stdin)
RALPH_AGENT_CMD='opencode run --auto --model anthropic/claude-sonnet-5-5' ralph build 1
```

### Optional: shorter commands

If you want `nix run ralph#opencode` from anywhere, add a flake registry entry:

```bash
nix registry add ralph path:$HOME/src/ralph.nix
# then:
nix run ralph#opencode
```

## Files

- `flake.nix` - flake wiring (llm-agents.nix input, devShells, package/app)
- `ralph.sh` - the loop script (plan/build, max iterations, agent selection; no default agent)
- `prompts/PROMPT_plan.md`, `prompts/PROMPT_build.md` - agent-neutral adaptations of the
  playbook's prompt templates, for use with non-Claude agents
- `ralph-playbook/` - git submodule, upstream reference (`files/` has the originals)
