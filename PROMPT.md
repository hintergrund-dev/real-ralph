# Ralph Execution Prompt

This prompt is the direct execution input for `loop.sh`.
Study `specs/*` to learn the requirements.

Read [IMPLEMENTATION_PLAN.md](/Users/max/Desktop/brantner/order-app-v3/IMPLEMENTATION_PLAN.md).

Pick the most important item to address or implement.

Before making changes, search the codebase using subagents. Do not assume an item is not already implemented.

Use as many subagents as needed for search, research, editing, and review. Use only one subagent when doing builds, tests, or other validation.

Implement one important item per loop.

After implementing functionality or resolving a problem, run the tests or build relevant to the changed unit first, then any broader validation needed for confidence.

Update `IMPLEMENTATION_PLAN.md` only after the build and tests pass.

If requirements are unclear or missing, stop and return control to the outer master agent so it can move back to the requirements phase.

If the most important item is complete and validated, either move to the next highest-priority item or stop when the plan is finished.

If you are blocked by a real dependency, missing access, or an unresolved product decision, document the blocker clearly so the outer master agent can decide what to do next.

If the plan is finished, print `RALPH_DONE: plan complete` before exiting.

If you are blocked, print `RALPH_BLOCKED: <reason>` before exiting.
