#!/usr/bin/env bash
# Ralph loop — fresh-context-per-iteration runner.
# Based on the Ralph Playbook (https://ClaytonFarr.github.io/ralph-playbook/):
#   - one task per iteration, then commit/push and start a new session
#   - plan mode and build mode swap only the prompt file
#   - backpressure comes from tests/lints/builds wired in AGENTS.md/prompt
#
# This script is agent-agnostic by design: it does not prefer or default to any
# particular coding agent. The playbook's own core loop is just
#   while :; do cat PROMPT.md | <your-agent>; done
# — any CLI that can read a prompt and run non-interactively to completion
# qualifies. You MUST tell it which agent to run, either via RALPH_AGENT_CMD
# (works with literally any agent, including ones this script has never heard
# of) or via RALPH_AGENT naming one of a few bundled convenience presets for
# agents shipped by numtide/llm-agents.nix. Neither is treated as "the" agent.
#
# Usage:
#   ralph init [claude]              # scaffold PROMPT_plan.md/PROMPT_build.md/AGENTS.md/
#                                     # IMPLEMENTATION_PLAN.md/specs/ into the current dir.
#                                     # Default prompts are agent-neutral (for opencode2/pi/
#                                     # custom agents); `ralph init claude` uses the
#                                     # playbook's own Claude-subagent prompts instead.
#   ralph [plan|build] [max_iterations]
#   RALPH_AGENT_CMD='claude -p --dangerously-skip-permissions --model opus' ralph build
#   RALPH_AGENT=opencode2 ralph plan 1
#   RALPH_AGENT=claude    ralph build
#   RALPH_AGENT=pi        ralph build
#
# Agent selection (required — no default):
#   RALPH_AGENT_CMD=<full command>        # primary interface; receives prompt on stdin.
#                                         # Works with any headless agent CLI, not just
#                                         # the presets below.
#   RALPH_AGENT=opencode|opencode2|claude|pi # convenience presets for llm-agents.nix agents;
#                                         # ignored if RALPH_AGENT_CMD is set.
#   RALPH_MODEL=<model>                   # optional, preset-specific format
#
# Notes:
# - Prompts are expected in the current project: PROMPT_plan.md / PROMPT_build.md
# - The loop is intentionally dumb: state lives in files/git, not in context.

set -euo pipefail

# Baked in at build time (see flake.nix) to the nix store paths of ./template and
# ./ralph-playbook/files, so `ralph init` works regardless of cwd.
TEMPLATE_DIR="@TEMPLATE_DIR@"
PLAYBOOK_FILES_DIR="@PLAYBOOK_FILES_DIR@"

if [ "${1:-}" = "init" ]; then
  if [ -e PROMPT_plan.md ] || [ -e PROMPT_build.md ]; then
    echo "Error: PROMPT_plan.md or PROMPT_build.md already exists in $(pwd); refusing to overwrite." >&2
    exit 1
  fi

  mkdir -p specs
  # Never clobber a project's existing AGENTS.md/IMPLEMENTATION_PLAN.md — append the
  # template section to it instead of silently skipping, so the content isn't lost.
  if [ -e AGENTS.md ]; then
    # shellcheck disable=SC2016 # backticks are literal markdown, not command substitution
    { printf '\n\n<!-- appended by `ralph init` -->\n\n'; cat "$TEMPLATE_DIR/AGENTS.md"; } >> AGENTS.md
    echo "AGENTS.md already existed; appended the template section to it."
  else
    cp "$TEMPLATE_DIR/AGENTS.md" .
  fi
  if [ -e IMPLEMENTATION_PLAN.md ]; then
    # shellcheck disable=SC2016 # backticks are literal markdown, not command substitution
    { printf '\n\n<!-- appended by `ralph init` -->\n\n'; cat "$TEMPLATE_DIR/IMPLEMENTATION_PLAN.md"; } >> IMPLEMENTATION_PLAN.md
    echo "IMPLEMENTATION_PLAN.md already existed; appended the template section to it."
  else
    cp "$TEMPLATE_DIR/IMPLEMENTATION_PLAN.md" .
  fi
  if [ "${2:-}" = "claude" ]; then
    cp "$PLAYBOOK_FILES_DIR/PROMPT_plan.md" .
    cp "$PLAYBOOK_FILES_DIR/PROMPT_build.md" .
    echo "Wrote PROMPT_plan.md/PROMPT_build.md (Claude Code subagent variant, from the playbook)."
  else
    cp "$TEMPLATE_DIR/PROMPT_plan.md" .
    cp "$TEMPLATE_DIR/PROMPT_build.md" .
    echo "Wrote PROMPT_plan.md/PROMPT_build.md (agent-neutral variant, for opencode2/pi/custom agents)."
  fi
  echo "Also wrote AGENTS.md, IMPLEMENTATION_PLAN.md, specs/ into $(pwd)."
  echo ""
  echo "Next:"
  echo "  \$EDITOR PROMPT_plan.md   # replace [project-specific goal]"
  echo "  \$EDITOR specs/overview.md"
  echo "  RALPH_AGENT=opencode2 ralph plan 1"
  exit 0
fi

if [ "${1:-}" = "plan" ]; then
  MODE="plan"
  PROMPT_FILE="PROMPT_plan.md"
  MAX_ITERATIONS=${2:-0}
elif [ "${1:-}" = "build" ]; then
  MODE="build"
  PROMPT_FILE="PROMPT_build.md"
  MAX_ITERATIONS=${2:-0}
elif [[ "${1:-}" =~ ^[0-9]+$ ]]; then
  MODE="build"
  PROMPT_FILE="PROMPT_build.md"
  MAX_ITERATIONS=$1
else
  MODE="build"
  PROMPT_FILE="PROMPT_build.md"
  MAX_ITERATIONS=0
fi

if [ -z "${RALPH_AGENT_CMD:-}" ] && [ -z "${RALPH_AGENT:-}" ]; then
  echo "Error: no agent selected. Set RALPH_AGENT_CMD=<full command> (any agent)" >&2
  echo "       or RALPH_AGENT=opencode|opencode2|claude|pi (bundled presets). No default is chosen for you." >&2
  exit 1
fi

# Run inside tmux for observability (attach/detach, scrollback). Opt out with RALPH_NO_TMUX=1.
if [ -z "${TMUX:-}" ] && [ "${RALPH_NO_TMUX:-}" != "1" ] && command -v tmux >/dev/null 2>&1; then
  session="ralph"
  window="$(basename "$(pwd)" | tr '.:' '_')-$(printf '%02x' $((RANDOM % 256)))"
  cmd=$(printf '%q ' "$0" "$@")
  cmd=${cmd% }
  if ! tmux has-session -t "$session" 2>/dev/null; then
    pane=$(tmux new-session -d -s "$session" -n "$window" -c "$(pwd)" -P -F '#{pane_id}')
    tmux send-keys -t "$pane" "$cmd" C-m
  else
    pane=$(tmux new-window -t "=$session" -n "$window" -c "$(pwd)" -P -F '#{pane_id}')
    tmux send-keys -t "$pane" "$cmd" C-m
  fi
  exec tmux attach-session -t "$session"
fi

AGENT="${RALPH_AGENT:-}"
ITERATION=0
CURRENT_BRANCH=$(git branch --show-current 2>/dev/null || echo "")

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Mode:   $MODE"
echo "Prompt: $PROMPT_FILE"
echo "Agent:  $(if [ -n "${RALPH_AGENT_CMD:-}" ]; then echo "custom (RALPH_AGENT_CMD)"; else echo "$AGENT"; fi)"
echo "Branch: ${CURRENT_BRANCH:-"(no git branch)"}"
[ "$MAX_ITERATIONS" -gt 0 ] && echo "Max:    $MAX_ITERATIONS iterations"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if [ ! -f "$PROMPT_FILE" ]; then
  echo "Error: $PROMPT_FILE not found in $(pwd)" >&2
  exit 1
fi

run_agent() {
  local prompt_file="$1"
  local prompt
  prompt="$(cat "$prompt_file")"

  # Explicit override wins: command must read the prompt from stdin.
  if [ -n "${RALPH_AGENT_CMD:-}" ]; then
    # shellcheck disable=SC2086
    printf '%s\n' "$prompt" | eval "$RALPH_AGENT_CMD"
    return
  fi

  case "$AGENT" in
    opencode|opencode2)
      # OpenCode headless mode. --auto auto-approves non-denied permissions (YOLO for the loop).
      # Fresh session per invocation = fresh context (core Ralph principle).
      local args=(opencode2 run --auto)
      if [ -n "${RALPH_MODEL:-}" ]; then
        args+=(--model "$RALPH_MODEL")
      fi
      if [ -n "${RALPH_FORMAT:-}" ]; then
        args+=(--format "$RALPH_FORMAT")
      fi
      "${args[@]}" "$prompt"
      ;;
    claude)
      # Claude Code headless mode, matching the playbook's files/loop.sh exactly:
      #   cat PROMPT.md | claude -p --dangerously-skip-permissions \
      #     --output-format=stream-json --model opus --verbose
      # --verbose + --output-format=stream-json are the playbook's defaults (consumed by
      # loop_streamed.sh/parse_stream.js for monitoring); override with RALPH_FORMAT if needed.
      local args=(claude -p --dangerously-skip-permissions --verbose)
      if [ -n "${RALPH_MODEL:-}" ]; then
        args+=(--model "$RALPH_MODEL")
      else
        args+=(--model opus)
      fi
      args+=(--output-format "${RALPH_FORMAT:-stream-json}")
      printf '%s\n' "$prompt" | "${args[@]}"
      ;;
    pi)
      # pi coding agent (llm-agents.nix#pi). Headless mode REQUIRES -p/--print; without it,
      # `pi "<prompt>"` launches the interactive TUI with the prompt pre-seeded instead of
      # running once and exiting, which would hang an unattended loop.
      # pi has no documented "skip permission prompt" flag (--approve/-a only trusts
      # project-local AGENTS.md/config files, it does not bypass tool-call confirmations);
      # verify with `pi --help` for your installed version if tool calls still block.
      local args=(pi -p)
      if [ -n "${RALPH_MODEL:-}" ]; then
        args+=(--model "$RALPH_MODEL")
      fi
      "${args[@]}" "$prompt"
      ;;
    *)
      echo "Unknown RALPH_AGENT='$AGENT'. Use opencode|opencode2|claude|pi or set RALPH_AGENT_CMD." >&2
      exit 1
      ;;
  esac
}

while true; do
  if [ "$MAX_ITERATIONS" -gt 0 ] && [ "$ITERATION" -ge "$MAX_ITERATIONS" ]; then
    echo "Reached max iterations: $MAX_ITERATIONS"
    break
  fi

  run_agent "$PROMPT_FILE"

  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    if [ -n "$CURRENT_BRANCH" ]; then
      git push origin "$CURRENT_BRANCH" || {
        echo "Push failed. Trying to set upstream..."
        git push -u origin "$CURRENT_BRANCH" || echo "Push skipped/failed."
      }
    else
      echo "No git branch detected; skipping push."
    fi
  fi

  ITERATION=$((ITERATION + 1))
  echo -e "\n\n======================== LOOP $ITERATION ========================\n"
done
