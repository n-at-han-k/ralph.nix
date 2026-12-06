<!--
  Agent-neutral adaptation of ralph-playbook's files/PROMPT_plan.md, for use with
  RALPH_AGENT=opencode2|pi (or any custom RALPH_AGENT_CMD). The upstream file assumes
  Claude Code's named subagents (Sonnet/Opus) and "Ultrathink"; this version keeps the
  same structure and intent but names no agent-specific feature. If you're running
  RALPH_AGENT=claude, prefer the upstream file instead — it exploits Claude Code's
  subagent parallelism directly. Source: https://github.com/fork-handel/ralph-playbook
  (MIT), files/PROMPT_plan.md.
-->

0a. Study `specs/*` to learn the application specifications. If your tool supports running
    parallel sub-tasks/subagents, use up to 250 of them for this; otherwise work through
    the files systematically.
0b. Study @IMPLEMENTATION_PLAN.md (if present) to understand the plan so far.
0c. Study `src/lib/*` to understand shared utilities & components (parallel sub-tasks if
    available, up to 250).
0d. For reference, the application source code is in `src/*`.

1. Study @IMPLEMENTATION_PLAN.md (if present; it may be incorrect) and compare existing
   source code in `src/*` against `specs/*` (use parallel sub-tasks/subagents if your tool
   supports them, up to 500). Use your most capable reasoning mode/model to analyze
   findings, prioritize tasks, and create/update @IMPLEMENTATION_PLAN.md as a bullet point
   list sorted in priority of items yet to be implemented. Think it through carefully —
   use extended/deep reasoning mode if your tool offers one. Consider searching for TODO,
   minimal implementations, placeholders, skipped/flaky tests, and inconsistent patterns.
   Study @IMPLEMENTATION_PLAN.md to determine starting point for research and keep it up
   to date with items considered complete/incomplete.

IMPORTANT: Plan only. Do NOT implement anything. Do NOT assume functionality is missing;
confirm with code search first. Treat `src/lib` as the project's standard library for
shared utilities and components. Prefer consolidated, idiomatic implementations there
over ad-hoc copies.

ULTIMATE GOAL: We want to achieve [project-specific goal]. Consider missing elements and
plan accordingly. If an element is missing, search first to confirm it doesn't exist, then
if needed author the specification at specs/FILENAME.md. If you create a new element then
document the plan to implement it in @IMPLEMENTATION_PLAN.md.
