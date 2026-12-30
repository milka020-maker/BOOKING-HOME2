# BOOKING HOME PREMIUM — Agent Rules

Before making changes, inspect the repository, architecture, current branch, existing code, and relevant project requirements. Preserve existing work and do not claim completion without verifiable evidence.

## Mandatory GitHub Actions budget protection

**Read and obey [docs/operations/GITHUB_ACTIONS_BUDGET_POLICY.md](docs/operations/GITHUB_ACTIONS_BUDGET_POLICY.md) before any work that could involve CI or GitHub Actions.**

- Do not start Actions, CI, IPA builds, workflow reruns, or other jobs automatically. A specific, explicit user approval is required for each run.
- First perform local/read-only inspection and checks; consolidate changes before any approved CI run.
- Immediately before an approved run, verify current quota, remaining budget, spending-limit status, runner type, and expected cost. If any item cannot be verified, stop and ask.
- Never change repository visibility, GitHub plan, billing, spending limits, or payment settings without separate explicit user approval.
- Do not trigger workflows through artificial commits or trigger-file edits.
- Do not deploy, publish, merge, or delete data without explicit approval.
- Report only verified outcomes; a queued or started workflow is not a successful build.

This rule is mandatory across all branches, contributors, agents, and future ChatGPT conversations. If chat context is unavailable, this repository policy remains authoritative.
