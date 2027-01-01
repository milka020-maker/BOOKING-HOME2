# GitHub Actions budget and execution policy

This policy is mandatory for every contributor, agent, workflow, and future maintenance session in BOOKING HOME PREMIUM.

## Default: do not run workflows

- Never dispatch, rerun, enable, or otherwise start GitHub Actions, CI, IPA packaging, or validation workflows unless the user explicitly approves that specific run.
- A general request to inspect, fix, prepare, or complete code is not permission to start Actions.
- Do not trigger workflows indirectly by pushing to a branch with a matching push trigger, editing trigger paths, creating artificial commits, or changing workflow configuration to force a run.
- Do not start parallel or duplicate runs. Prefer one consolidated run after all relevant code and static checks are complete and the user approves it.
- Do not treat a queued, requested, or started workflow as a successful validation or build.

## Required preflight before an approved run

Before any user-approved Actions run, inspect and report:

1. Current repository, branch, commit SHA, and exact workflow to be run.
2. GitHub Actions billing page: included minutes, consumed minutes, remaining allowance, reset date, and any spending cap or billing restriction visible to the account.
3. Current Actions storage usage and limit, where visible.
4. Runner type and expected cost. Distinguish standard GitHub-hosted runners from larger or self-hosted runners; never infer cost from a runner label alone.
5. Existing queued, in-progress, or recently failed runs that could duplicate the requested work.
6. Expected workflow duration and whether the workflow performs tests, compilation, signing, packaging, upload, or deployment.

If billing, quota, runner pricing, or account-level restrictions cannot be verified, state that limitation and do not start the run until the user explicitly confirms proceeding despite the unknown.

## Efficient validation

- Perform read-only inspection, source review, diff review, and available local checks first.
- Do not install large toolchains or resolve dependencies solely to simulate CI without a clear need.
- Do not create or fabricate lockfiles. Generate dependency lockfiles only with the project's actual package manager and compatible SDK; record the toolchain version and verify the resulting diff.
- Consolidate related changes before requesting a single approved validation run.
- Avoid retrying infrastructure failures without evidence that the cause has been resolved. A runner allocation or GitHub service error is not evidence of a source-code defect.
- Preserve logs and run identifiers for any approved workflow.

## Restricted operations

- No IPA build, signing, artifact upload, publication, deployment, release, branch merge, repository visibility change, billing change, spending-limit change, or data deletion without the user's explicit authorization for that operation.
- Do not change billing or payment settings as part of a build troubleshooting task.
- Do not remove or replace a previous working artifact until the new artifact has been successfully validated and the user authorizes replacement.

## Reporting requirements

For every validation, report the exact command or workflow, branch and commit, and observed result. Clearly distinguish:
- verified successful;
- failed, with the observed error;
- not run;
- blocked because required access, SDK, quota, or approval was unavailable.

Never mark a requirement complete without reproducible evidence.
