# BOOKING HOME PREMIUM — Agent Rules

Before making changes, inspect the repository, architecture, current branch, existing code, and relevant project requirements. Preserve existing work and do not claim completion without verifiable evidence.

## GitHub Actions and builds

The mandatory policy is [docs/operations/GITHUB_ACTIONS_BUDGET_POLICY.md](docs/operations/GITHUB_ACTIONS_BUDGET_POLICY.md). It applies across branches, contributors, agents, and future ChatGPT conversations.

- Do not start Actions, CI, IPA builds, workflow reruns, or other jobs automatically; run them only when the user explicitly approves the specific run.
- Before an approved run, verify the current quota, billing/spending limit, reset date, storage, runner type, and expected cost. If any required billing or cost information is unavailable, report the limitation and wait for explicit confirmation.
- First perform read-only inspection and available local checks; consolidate changes before an approved CI run.
- Do not trigger workflows through artificial commits or trigger-file edits.
- Do not deploy, publish, merge, change billing or spending limits, or delete data without explicit approval.
- Report only verified outcomes; a queued or started workflow is not a successful build.

These rules apply across branches, contributors, agents, and future ChatGPT conversations. If chat context is unavailable, this repository policy remains authoritative.
