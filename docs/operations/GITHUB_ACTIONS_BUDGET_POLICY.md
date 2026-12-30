# GitHub Actions Budget Protection Policy

**Status: mandatory project rule. Applies to every contributor, assistant, agent, automation, and future chat working in this repository.**

## 1. Default: no workflow runs

- Never start GitHub Actions, CI, IPA builds, validation workflows, reruns, or other workflow jobs automatically.
- A code or documentation commit must not be used as an excuse to trigger a build.
- A workflow may be started only after the user gives explicit permission for that specific run.
- A previous approval applies only to the run it named; it is not standing approval for later runs.
- Do not create artificial commits, edit trigger files, push empty commits, or use other workarounds to start workflows.

## 2. Work before CI

Before considering any workflow run:
1. Inspect the current repository, target branch, working tree/diff, relevant code, and workflow definitions.
2. Perform available local and read-only checks first.
3. Fix and consolidate related changes before using CI.
4. Avoid repeated, parallel, speculative, or intermediate runs.
5. Prefer one carefully selected workflow that answers the actual verification question.

## 3. Mandatory pre-run budget check

Immediately before any user-approved run, inspect and report:
- current Actions minutes/compute usage and remaining included allowance;
- current spending limit and whether it blocks execution;
- storage usage where relevant;
- runner type and expected cost/consumption;
- exact workflow to be run and why it is necessary.

If the quota, billing state, runner cost, or expected consumption cannot be verified, do not start the workflow. Ask the user before proceeding.

## 4. Account and repository settings are protected

Without separate, explicit user approval, do not:
- change repository visibility (Public/Private);
- change GitHub plan, billing, spending limits, or payment settings;
- enable paid runners or paid services;
- change organization/account billing settings.

Do not suggest that changing visibility or billing is an automatic workaround.

## 5. Preserve evidence and avoid false completion claims

- Record the workflow name, run URL/ID, commit SHA, result, and artifact link when a run is authorized.
- A queued, requested, or started run is not a successful build.
- Never claim that an IPA, test, or validation succeeded without verifiable run output and artifact/evidence.
- If a workflow fails before runner assignment, report that separately from source-code compilation or test failures.

## 6. Scope and safe operation

- Do not deploy, publish, merge pull requests, delete data, or modify protected settings without explicit approval.
- Do not modify workflow triggers or workflow definitions merely to save or spend quota without first explaining the impact and obtaining approval when needed.
- Keep work on the user-designated repository and branch. Preserve existing working versions and history.

## 7. Required assistant handoff

At the start of work in a new chat, read this policy and the root `AGENTS.md`. Treat this document as the source of truth even if chat memory or previous conversation summaries are missing or conflict with it.

**Priority rule: protect the Actions budget first. Complete local/read-only work and consolidate changes; run CI or build only with specific user approval and a verified budget check.**
