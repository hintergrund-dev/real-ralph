#!/usr/bin/env bash
#
# Ralph loop -- provider-parameterized execution loop for IMPLEMENTATION_PLAN.md
#
# Usage:
#   ./ralph/scripts/loop.sh <cli> [--max-iterations <n>] [--model <model>]
#
# Examples:
#   ./ralph/scripts/loop.sh codex
#   ./ralph/scripts/loop.sh claude --max-iterations 10
#   ./ralph/scripts/loop.sh copilot --model gpt-5
#   ./ralph/scripts/loop.sh gemini --max-iterations 5
#   ./ralph/scripts/loop.sh opencode --model openai/gpt-5
#
# One-shot commands used by this wrapper:
#   - Claude Code: `claude -p ...`
#   - Codex CLI: `codex exec ...`
#   - GitHub Copilot CLI: `copilot -p ...`
#   - Gemini CLI: `gemini -p ...`
#   - OpenCode: `opencode run ...`
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$SCRIPT_DIR"
SUMMARIES_DIR="$PROJECT_ROOT/summaries"

RALPH_FILE="$PROJECT_ROOT/RALPH.md"
PROMPT_FILE="$PROJECT_ROOT/PROMPT.md"
PLAN_FILE="$PROJECT_ROOT/IMPLEMENTATION_PLAN.md"
SPECS_DIR="$PROJECT_ROOT/specs"

MAX_ITERATIONS=15
MODEL=""

usage() {
    cat <<EOF
Usage: $0 <cli> [--max-iterations <n>] [--model <model>]

This loop executes Ralph directly from PROMPT.md + IMPLEMENTATION_PLAN.md.
Legacy todo-based Ralph files are intentionally not used here.

Supported cli values:
  claude
  codex
  copilot
  gemini
  opencode

Options:
  --max-iterations <n>   Safety cap for the loop (default: 15)
  --model <model>        Provider-specific model override
EOF
}

if [[ $# -lt 1 ]]; then
    usage
    exit 1
fi

CLI="$1"
shift

while [[ $# -gt 0 ]]; do
    case "$1" in
        --max-iterations)
            MAX_ITERATIONS="$2"
            shift 2
            ;;
        --model)
            MODEL="$2"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage
            exit 1
            ;;
    esac
done

for file in "$RALPH_FILE" "$PROMPT_FILE" "$PLAN_FILE"; do
    if [[ ! -f "$file" ]]; then
        echo "ERROR: Required file not found: $file" >&2
        exit 1
    fi
done

if [[ ! -d "$SPECS_DIR" ]]; then
    echo "ERROR: specs/ directory not found: $SPECS_DIR" >&2
    exit 1
fi

if ! command -v "$CLI" >/dev/null 2>&1; then
    echo "ERROR: CLI not found on PATH: $CLI" >&2
    exit 1
fi

mkdir -p "$SUMMARIES_DIR"

has_unchecked_tasks() {
    grep -q '^- \[ \]' "$PLAN_FILE"
}

build_prompt() {
    local iteration="$1"

    cat "$PROMPT_FILE"
    cat <<EOF

---

## Ralph Loop Context

- Iteration: $iteration of $MAX_ITERATIONS
- Provider CLI: $CLI
- Project root: $PROJECT_ROOT
- Read [RALPH.md]($RALPH_FILE), all files in \`specs/\`, and [IMPLEMENTATION_PLAN.md]($PLAN_FILE) before changing code.
- Work only on the highest-priority unchecked checkbox in \`IMPLEMENTATION_PLAN.md\`.
- After implementation, run focused validation first, then update \`IMPLEMENTATION_PLAN.md\`.
- If no unchecked checkboxes remain, print exactly: \`RALPH_DONE: plan complete\`.
- If you are blocked by missing information, access, or a hard dependency, print exactly: \`RALPH_BLOCKED: <reason>\`.
EOF
}

run_provider() {
    local prompt="$1"

    case "$CLI" in
        claude)
            if [[ -n "$MODEL" ]]; then
                claude -p \
                    --dangerously-skip-permissions \
                    --model "$MODEL" \
                    "$prompt"
            else
                claude -p \
                    --dangerously-skip-permissions \
                    "$prompt"
            fi
            ;;
        codex)
            if [[ -n "$MODEL" ]]; then
                codex exec \
                    -C "$PROJECT_ROOT" \
                    --full-auto \
                    -m "$MODEL" \
                    "$prompt"
            else
                codex exec \
                    -C "$PROJECT_ROOT" \
                    --full-auto \
                    "$prompt"
            fi
            ;;
        copilot)
            if [[ -n "$MODEL" ]]; then
                copilot -p "$prompt" -s --no-ask-user --allow-all-tools --model "$MODEL"
            else
                copilot -p "$prompt" -s --no-ask-user --allow-all-tools
            fi
            ;;
        gemini)
            if [[ -n "$MODEL" ]]; then
                gemini -p "$prompt" -m "$MODEL"
            else
                gemini -p "$prompt"
            fi
            ;;
        opencode)
            if [[ -n "$MODEL" ]]; then
                opencode run -m "$MODEL" "$prompt"
            else
                opencode run "$prompt"
            fi
            ;;
        *)
            echo "ERROR: Unsupported cli '$CLI'" >&2
            exit 1
            ;;
    esac
}

if ! has_unchecked_tasks; then
    echo "No unchecked tasks in $PLAN_FILE"
    exit 0
fi

echo "============================================"
echo "  Ralph Loop"
echo "  CLI:            $CLI"
echo "  Max iterations: $MAX_ITERATIONS"
echo "  Plan:           $PLAN_FILE"
echo "  Started:        $(date)"
echo "============================================"

FINAL_STATUS="incomplete"

for ((iteration=1; iteration<=MAX_ITERATIONS; iteration++)); do
    if ! has_unchecked_tasks; then
        FINAL_STATUS="done"
        echo "No unchecked tasks remain before iteration $iteration."
        break
    fi

    run_ts="$(date +%Y-%m-%d_%H-%M-%S)"
    summary_file="$SUMMARIES_DIR/ralph_${CLI}_${run_ts}_iter${iteration}.md"
    output_file="$(mktemp)"
    trap 'rm -f "$output_file"' EXIT

    prompt_content="$(build_prompt "$iteration")"

    {
        echo "# Ralph Summary -- Iteration $iteration"
        echo
        echo "- **CLI:** $CLI"
        echo "- **Started:** $(date -u +%Y-%m-%dT%H:%M:%SZ)"
        echo "- **Plan:** $PLAN_FILE"
        echo
        echo "---"
        echo
    } > "$summary_file"

    echo ""
    echo "--- Starting Ralph Iteration $iteration ---"

    set +e
    run_provider "$prompt_content" 2>&1 \
        | tee "$output_file" \
        | tee -a "$summary_file"
    exit_code=${PIPESTATUS[0]}
    set -e

    {
        echo
        echo "---"
        echo
        echo "- **Ended:** $(date -u +%Y-%m-%dT%H:%M:%SZ)"
        echo "- **Exit code:** $exit_code"
    } >> "$summary_file"

    if grep -q 'RALPH_DONE:' "$output_file"; then
        FINAL_STATUS="done"
        echo "Agent signaled completion. Exiting loop."
        break
    fi

    if grep -q 'RALPH_BLOCKED:' "$output_file"; then
        FINAL_STATUS="blocked"
        echo "Agent reported a blocker. Exiting loop."
        break
    fi

    if ! has_unchecked_tasks; then
        FINAL_STATUS="done"
        echo "Implementation plan is complete. Exiting loop."
        break
    fi

    if [[ $exit_code -ne 0 ]]; then
        FINAL_STATUS="failed"
        echo "CLI exited with status $exit_code. Exiting loop."
        break
    fi
done

echo ""
echo "============================================"
echo "  Ralph Loop Finished"
echo "  CLI:    $CLI"
echo "  Status: $FINAL_STATUS"
echo "============================================"
