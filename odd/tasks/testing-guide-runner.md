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
- Work unit: implementation in one commit, followed by one corrective clean-environment verification commit.

## Tasks

- [x] **TESTDOC-01 — Explain the suites**
  - Route: delegated, because implementation requires coordinated analysis and writes across multiple non-trivial files.
  - Acceptance: `docs/testing.md` explains prerequisites, backend and frontend coverage, isolation, exact commands, expected outcomes, limitations, and troubleshooting.
- [x] **TESTDOC-02 — Add the PowerShell runner**
  - Route: delegated under the same writer as TESTDOC-01.
  - Acceptance: `scripts/test.ps1` resolves the repository root, fails fast, validates required tools/files, and runs backend tests, frontend tests, and the frontend production build.
- [x] **TESTDOC-03 — Link and verify**
  - Route: delegated under the same writer as TESTDOC-01.
  - Acceptance: `README.md` links the guide and runner; the runner completes successfully; Markdown and PowerShell changes pass structural checks.
  - Status: complete using a clean external Python 3.11 virtual environment through the runner's optional `-BackendPython` parameter.

## Verification Evidence

- Initial repository-environment run: failed fast during backend collection as designed; pytest exit code `4`, runner exit code `1`.
- Initial blocker: `ImportError: cannot import name 'ArgsKwargs' from 'pydantic_core._pydantic_core'`; the existing environment reports Python `3.11.9`, `pydantic` `2.14.1`, and `pydantic_core` `2.50.1`.
- The initial independent frontend checks passed with `5` test files, `17` tests, and a `47`-module production build.
- PowerShell AST parser: passed with `0` errors.
- `git diff --check`: passed with exit code `0`; Git emitted only Windows LF-to-CRLF working-copy notices for the three changed files.
- Authorized-path check: passed with only `scripts/test.ps1`, `docs/testing.md`, and `odd/tasks/testing-guide-runner.md` changed.
- Docker, PostgreSQL, application servers, database operations, and application remote calls were not run; only the authorized clean-temp dependency install contacted package sources.
- Clean verification environment: `C:\Users\marco\AppData\Local\Temp\opencode\conciliador-test-venv` with Python `3.11.9`; the repository `backend/.venv` was preserved.
- `C:\Users\marco\AppData\Local\Temp\opencode\conciliador-test-venv\Scripts\python.exe -m pip install -e "backend[test]"`: passed from the repository root.
- `C:\Users\marco\AppData\Local\Temp\opencode\conciliador-test-venv\Scripts\python.exe -m pip check`: passed with `No broken requirements found.`
- `powershell -ExecutionPolicy Bypass -File .\scripts\test.ps1 -BackendPython "C:\Users\marco\AppData\Local\Temp\opencode\conciliador-test-venv\Scripts\python.exe"`: passed all three stages.
- Backend pytest: `44 passed`, `1` deprecation warning, in `6.65s`.
- Frontend Vitest: `5` test files and `17` tests passed in `8.26s`.
- Frontend production build: passed with `47` modules transformed in `1.27s`.

## Route Evidence

- One bounded writer handled TESTDOC-01 through TESTDOC-03 because the guide, runner, README link, and verification record form one reviewable work unit.
- The implementation remained within its four authorized paths; this corrective verification changed only its three currently authorized paths.
- Runtime harness: the runner was invoked from the repository root with a clean external Python executable and completed backend pytest, frontend Vitest, and the production build.
- Rollback boundary: remove `docs/testing.md` and `scripts/test.ps1`, then revert the testing links in `README.md` and this task record.
- Implementation commit: `7afe7fa4d4a69ca0b3172ffd83acbf96f391181c` (`docs(testing): add guide and test runner`).
- Verification commit: recorded by Git history as `docs(testing): verify runner in clean environment`.

## Progress

- Feature document created before implementation.
- Canonical English testing guide created with suite maps, isolation boundaries, limitations, expected results, and troubleshooting.
- Windows PowerShell 5.1 runner created with prerequisite checks, root-relative execution, native exit-code handling, and location restoration.
- Root README linked to the guide and runner without duplicating the technical guide.
- Full verification attempted; frontend and structural checks passed, while backend collection exposed an out-of-scope environment mismatch.
- Runner extended with an optional backend Python path while retaining the repository virtual environment as its default.
- Full clean-environment verification passed without modifying the existing repository virtual environment.

## Next Step

Optionally push the completed branch and open a pull request, subject to explicit user approval.
