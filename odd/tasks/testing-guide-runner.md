# Testing Guide and Runner

## Objective

Provide one canonical explanation of the automated test suites and one Windows PowerShell command that runs the same backend, frontend, and build checks used by CI.

## Problem and Why

Testing instructions are currently distributed across the root README, component READMEs, package manifests, and GitHub Actions. Contributors and evaluators need a short guide that explains what each suite proves, what it does not prove, and how to execute all checks consistently.

## Scope

- Add `docs/testing.md` as the canonical human-readable testing guide.
- Add `scripts/test.ps1` as a fail-fast Windows PowerShell runner.
- Link the canonical guide and runner from `README.md`.
- Keep functional product documentation separate from technical testing documentation.

## Non-goals

- No production code changes.
- No new test cases, coverage tooling, linting, or PostgreSQL integration harness.
- No changes to CI, dependencies, Docker, deployment, or application behavior.

## Authorized Scope

- `docs/testing.md`
- `scripts/test.ps1`
- `README.md`
- `odd/tasks/testing-guide-runner.md`

## Delivery

- Strategy: `ask-on-risk`.
- Forecast: approximately 180 authored changed lines.
- Chained PRs: not expected.
- Work unit: documentation, runner, verification evidence, and task record in one commit.

## Tasks

- [x] **TESTDOC-01 — Explain the suites**
  - Route: delegated, because implementation requires coordinated analysis and writes across multiple non-trivial files.
  - Acceptance: `docs/testing.md` explains prerequisites, backend and frontend coverage, isolation, exact commands, expected outcomes, limitations, and troubleshooting.
- [x] **TESTDOC-02 — Add the PowerShell runner**
  - Route: delegated under the same writer as TESTDOC-01.
  - Acceptance: `scripts/test.ps1` resolves the repository root, fails fast, validates required tools/files, and runs backend tests, frontend tests, and the frontend production build.
- [ ] **TESTDOC-03 — Link and verify**
  - Route: delegated under the same writer as TESTDOC-01.
  - Acceptance: `README.md` links the guide and runner; the runner completes successfully; Markdown and PowerShell changes pass structural checks.
  - Status: README and structural acceptance are complete, but the full runner is blocked by the existing backend virtual environment.

## Verification Evidence

- `powershell -ExecutionPolicy Bypass -File .\scripts\test.ps1` from the repository root: failed fast during backend collection as designed; pytest exit code `4`, runner exit code `1`.
- Backend blocker: `ImportError: cannot import name 'ArgsKwargs' from 'pydantic_core._pydantic_core'`; the existing environment reports Python `3.11.9`, `pydantic` `2.14.1`, and `pydantic_core` `2.50.1`.
- Because the runner is fail-fast, its frontend and build stages did not execute after the backend failure.
- `npm --prefix frontend test`: passed independently with `5` test files and `17` tests.
- `npm --prefix frontend run build`: passed independently with `47` modules transformed.
- PowerShell AST parser: passed with `0` errors.
- `git diff --check`: passed with exit code `0`; Git emitted only the existing Windows LF-to-CRLF working-copy notice for `README.md`.
- Docker, PostgreSQL, application servers, installs, database operations, and remote calls were not run.

## Route Evidence

- One bounded writer handled TESTDOC-01 through TESTDOC-03 because the guide, runner, README link, and verification record form one reviewable work unit.
- Changes remained within the four authorized paths.
- Runtime harness: the new runner was invoked from the repository root and demonstrated fail-fast behavior at the backend dependency error.
- Rollback boundary: remove `docs/testing.md` and `scripts/test.ps1`, then revert the testing links in `README.md` and this task record.
- Commit: recorded by Git history.

## Progress

- Feature document created before implementation.
- Canonical English testing guide created with suite maps, isolation boundaries, limitations, expected results, and troubleshooting.
- Windows PowerShell 5.1 runner created with prerequisite checks, root-relative execution, native exit-code handling, and location restoration.
- Root README linked to the guide and runner without duplicating the technical guide.
- Full verification attempted; frontend and structural checks passed, while backend collection exposed an out-of-scope environment mismatch.

## Next Step

Repair the existing backend virtual environment outside this work unit, rerun `powershell -ExecutionPolicy Bypass -File .\scripts\test.ps1`, and complete TESTDOC-03 when all three stages pass.
