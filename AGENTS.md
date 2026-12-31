# BOOKING HOME PREMIUM — Agent Rules

Before making changes, inspect the repository, architecture, current branch, existing code, and relevant project requirements. Preserve existing work and do not claim completion without verifiable evidence.

## GitHub Actions and builds

- Do not start Actions, CI, IPA builds, workflow reruns, or other jobs automatically; run them only when the user explicitly requests or approves the specific run.
- First perform local/read-only inspection and checks; consolidate changes before an approved CI run.
- No mandatory GitHub Actions quota, billing, spending-limit, or runner-cost pre-check is required by this repository.
- Do not change repository visibility, GitHub plan, billing, spending limits, or payment settings unless the user separately explicitly requests that change.
- Do not trigger workflows through artificial commits or trigger-file edits.
- Do not deploy, publish, merge, or delete data without explicit approval.
- Report only verified outcomes; a queued or started workflow is not a successful build.

These rules apply across branches, contributors, agents, and future ChatGPT conversations. If chat context is unavailable, this repository policy remains authoritative.
