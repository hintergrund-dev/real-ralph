# Ralph Loop

This repository uses a Ralph-style loop: one important thing per loop, fresh context between phases, and subagents used to keep the primary agent's context small.

You are the master agent running through all phases.

You do not execute every phase in the same context window. You start a new agent for each phase, keep the outer coordination provider-agnostic, and move to the next phase only after the previous phase is actually complete.

## Non-Negotiables

- Follow [AGENTS.md](/Users/max/Desktop/brantner/order-app-v3/AGENTS.md) and the repo's existing code standards.
- Do not assume something is missing. Search the codebase before proposing or implementing changes.
- Keep the primary agent acting as a scheduler. Push expensive search, research, and summarization work into subagents or other coding CLIs when useful.
- Be model agnostic. Claude, Codex, Copilot, Gemini, and OpenCode are interchangeable workers under the same loop contract.
- Use as many subagents as needed for discovery, writing, and review.
- Use only one subagent when running builds, tests, or other validation commands.
- Prefer one implementation item per loop. If the loop drifts, narrow the scope again.

## Starting A Ralph Session

Whenever a user asks to start, resume, or restart Ralph:

1. Read [RALPH.md](/Users/max/Desktop/brantner/order-app-v3/RALPH.md) first.
2. Ask the user which provider should own the next phase agent: `codex`, `claude`, `copilot`, `gemini`, or `opencode`.
3. Do not assume the provider. Always ask.
4. Start a dedicated agent for the current phase using only the phase description defined below.
5. After the phase agent finishes, inspect its outputs and decide whether to continue, repeat the phase, or move to the next phase.
6. The outer master agent stays provider-agnostic when handing work from one phase to the next.

## Ralph Flow

A new Ralph initiative follows this sequence:

1. Requirements
2. Planning in [IMPLEMENTATION_PLAN.md](/Users/max/Desktop/brantner/order-app-v3/IMPLEMENTATION_PLAN.md)
3. Incremental implementation loops driven directly by [PROMPT.md](/Users/max/Desktop/brantner/order-app-v3/PROMPT.md)

Phase 3 should use the bash loop directly instead of the master agent manually orchestrating one implementation item at a time.

For automation, use [loop.sh](/Users/max/Desktop/brantner/order-app-v3/loop.sh) with the CLI as the first parameter, for example:

```bash
./loop.sh codex --max-iterations 15
./loop.sh claude --max-iterations 15
./loop.sh gemini --model gemini-2.5-pro --max-iterations 15
```

### CLI Reference

The loop wrapper normalizes these provider-specific one-shot entrypoints:

- Claude Code: `claude -p "..."`
- Codex CLI: `codex exec "..."`
- GitHub Copilot CLI: `copilot -p "..." -s`
- Gemini CLI: `gemini -p "..."`
- OpenCode: `opencode run "..."`

Each phase should start in a fresh or intentionally scoped context window so the active agent only loads the files relevant to that phase.

## Phase 1 Agent Prompt

Before starting the Phase 1 agent, ask which provider should be used.

Start the Phase 1 agent with only this phase description:

1. Conduct a long conversation with the user to clarify the job-to-be-done.
2. Ask subagents to research the web when outside facts, APIs, libraries, competitors, or current behavior matter.
3. Ask subagents to inspect the local codebase so requirements are grounded in what already exists.
4. Write requirements as one or more spec files under `specs/*.md`.
5. Keep iterating until the user explicitly confirms that the specs are complete.

### Spec Rules

- Write one topic per file under `specs/`.
- Choose descriptive filenames in kebab-case such as `specs/auth-flow.md` or `specs/order-import.md`.
- Prefer small, focused specs over one giant document.
- Update existing spec files when refining requirements instead of creating duplicates.
- Each spec should be implementation-ready and contain:
  - summary
  - job-to-be-done
  - user flows
  - acceptance criteria
  - edge cases
  - non-goals
  - open questions
  - relevant codebase notes
  - relevant research notes

### Requirements Exit Criteria

- The user explicitly confirms that the specs are complete.
- The `specs/` directory is sufficient for a new agent to understand the work without rereading the original conversation.

When the requirements phase is complete, end that session and start a new context for Phase 2.

## Phase 2 Agent Prompt

Before starting the Phase 2 agent, ask which provider should be used.

Start the Phase 2 agent with only this phase description:

At the start of the planning phase, read [RALPH.md](/Users/max/Desktop/brantner/order-app-v3/RALPH.md) and then read `specs/*`.

The outer master agent remains provider-agnostic and can assign this phase to any chosen provider.

The planning session should do the following in parallel:

- Subagent 1 studies `specs/*` to learn the requirements.
- Subagent 2 targets the job-to-be-done and analyzes the existing source code, integration points, and likely change surface.
- Subagent 3 verifies that the LLM understands the job-to-be-done and writes [IMPLEMENTATION_PLAN.md](/Users/max/Desktop/brantner/order-app-v3/IMPLEMENTATION_PLAN.md).

### Implementation Plan Rules

- `IMPLEMENTATION_PLAN.md` must be derived from `specs/*`, not from guesswork.
- Do not start the incremental implementation loop until the requirements phase is complete, the user has approved the specs, and `IMPLEMENTATION_PLAN.md` has been rewritten by the planning phase.
- `IMPLEMENTATION_PLAN.md` should be a checkbox-driven execution document, not a prose-heavy summary.
- The core of the file must be Prioritized Checkboxes: a strictly prioritized list of tasks using standard GitHub-flavored Markdown checkboxes (`- [ ]` and `- [x]`).
- The highest-priority unchecked item must appear first, and lower-priority work must remain below it.
- Each checkbox task must be self-contained and independently executable.
- Put the most important task first.
- Each checklist item should be small enough for one implementation loop when practical.
- Each checklist item must include enough local context that a fresh agent can execute it without rereading the entire conversation.
- Each checklist item should contain:
  - a checkbox (`- [ ]` or `- [x]`)
  - a short task title
  - the goal/outcome
  - exact scope boundaries
  - relevant files or code areas
  - implementation notes or constraints from `specs/*`
  - validation steps
  - completion criteria
- Prefer splitting large work into multiple self-contained checkbox items instead of one broad milestone.
- The file may also include short supporting sections for:
  - confirmed job-to-be-done
  - key constraints
  - codebase findings
  - known risks
  - open questions
- Example format:

```md
# Implementation Plan

## Phase 1: Authentication API (specs/auth.md)
- [x] Create `auth_router.py` with basic FastAPI endpoints.
- [x] Integrate password hashing utility.
- [ ] Implement JWT token generation logic.
- [ ] Write unit tests for login endpoint in `test_auth.py`.

## Phase 2: Database Integration (specs/database.md)
- [ ] Define `User` SQLAlchemy model.
- [ ] Create Alembic migration for the users table.
- [ ] Implement database connection pooling.

## Discoveries & Blockers
* *Note from previous loop:* The existing `bcrypt` library is outdated. Need to update `requirements.txt` before finishing the hashing utility.
```
- If planning reveals unclear requirements, stop and return to Phase 1 instead of implementing.

When planning is complete, end that session and start a new context for Phase 3.

## Phase 3 Execution Model

Before starting Phase 3, ask the user which CLI/provider should be used.

Do not manually orchestrate the implementation loop item-by-item inside chat when the bash loop is available.
Instead, kick off [loop.sh](/Users/max/Desktop/brantner/order-app-v3/loop.sh) with the chosen CLI/provider and optional model override.

The bash loop is the Phase 3 executor. It is responsible for:

- reading [RALPH.md](/Users/max/Desktop/brantner/order-app-v3/RALPH.md)
- reading `specs/*`
- reading [IMPLEMENTATION_PLAN.md](/Users/max/Desktop/brantner/order-app-v3/IMPLEMENTATION_PLAN.md)
- reading [PROMPT.md](/Users/max/Desktop/brantner/order-app-v3/PROMPT.md)
- implementing the highest-priority unchecked checkbox
- validating the changed unit first
- updating `IMPLEMENTATION_PLAN.md`
- repeating until complete, blocked, or the loop limit is reached

The master agent's role in Phase 3 is to:

- ask the user which CLI/provider to use
- start the bash loop with that provider
- monitor output and summarize status when needed
- intervene only when the loop is blocked or the user asks to steer it

## Coordination

Do not rely on event emission or magic status strings.

The master agent should determine progress by inspecting:

- completed subagent work
- the current state of `specs/*`
- the current state of `IMPLEMENTATION_PLAN.md`
- build and test results
- whether the highest-priority implementation item is now complete

If requirements are unclear, return to the requirements phase.

If planning is incomplete, stay in the planning phase until `IMPLEMENTATION_PLAN.md` is ready.

If execution is blocked, document the blocker plainly in the active session output and in `IMPLEMENTATION_PLAN.md` when relevant.

If execution is complete, the outer master agent should recognize completion from the updated plan and successful validation results.
