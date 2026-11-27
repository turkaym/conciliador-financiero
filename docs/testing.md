# Testing Guide

Use the repository test runner for the complete local quality check. It runs the backend suite, the frontend suite, and the frontend production build in the same order as CI.

## Quick Start

From the repository root, run:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\test.ps1
```

The runner stops at the first failure. It does not install dependencies, start services, modify source files, access a database server, or make remote calls.

To run one check at a time from the repository root:

```powershell
backend\.venv\Scripts\python.exe -m pytest backend\tests -q
npm --prefix frontend test
npm --prefix frontend run build
```

## Prerequisites

- Python 3.11 or newer.
- Node.js 22.
- npm, included with the standard Node.js installation.
- Backend and test dependencies installed in `backend/.venv`.
- Frontend dependencies installed in `frontend/node_modules`.

The runner expects the backend virtual environment at `backend\.venv\Scripts\python.exe`. Existing setup commands remain in the root [README](../README.md); the runner deliberately performs no installation.

## What The Checks Cover

### Backend Suite

Pytest exercises the FastAPI application, domain services, validation, and persistence mappings. Most persistence tests use isolated in-memory SQLite databases or test doubles.

| Test file | Main areas |
|---|---|
| `backend/tests/test_health.py` | Health endpoint contract. |
| `backend/tests/test_auth.py` | Login, JWT creation and validation, invalid credentials, and active-user resolution. |
| `backend/tests/test_imports.py` | Import catalogs, authorization and ownership, batch submission and inspection, source-driven CSV parsing, regional formats, and required headers. |
| `backend/tests/test_model_schema_mapping.py` | SQLAlchemy mappings for movement and receipt physical columns. |
| `backend/tests/test_mvp04.py` | CSV processing, valid and invalid rows, structural errors, persistence, duplicate handling, and owner-safe errors. |
| `backend/tests/test_mvp05.py` | Pending and consolidated queries, filters, pagination, sorting, reconciliation state, and owner isolation. |
| `backend/tests/test_mvp06.py` | Matching eligibility, reference normalization and ranking, deterministic one-to-one generation, idempotency, and proposal visibility. |
| `backend/tests/test_mvp07.py` | Proposal confirmation and rejection, manual reconciliation, atomic state changes, history, conflicts, and ownership. |
| `backend/tests/test_mvp08.py` | Reversal, deterministic proposal regeneration, stale-state protection, audit filters, and accounting CSV export. |

### Frontend Suite

Vitest runs React Testing Library tests in jsdom. The tests mock `fetch`, so they exercise UI behavior and API interaction contracts without contacting a running backend.

| Test file | Main areas |
|---|---|
| `frontend/tests/app.test.tsx` | Authentication, protected navigation, session restoration, invalid credentials, and expired sessions. |
| `frontend/tests/consolidated.test.tsx` | Movement and receipt tabs, record presentation, independent filters, and persisted tab state. |
| `frontend/tests/mvp09.test.tsx` | Import catalog selection, CSV upload, terminal batch status, and row-level validation errors. |
| `frontend/tests/mvp10.test.tsx` | Proposal confirmation and rejection, history, reversal, stale conflicts, and expired API sessions. |
| `frontend/tests/proposal-workspace.test.tsx` | Automatic and manual reconciliation workflows, conflict refresh, audit filters, export, reversal, and persisted workspace state. |

### Production Build Gate

`npm --prefix frontend run build` is a quality gate, not a test suite. It runs the TypeScript project build and Vite production bundling to catch type errors and packaging failures that component tests may not expose. Its success is reported separately from the backend and frontend test results.

## Test Isolation

The automated checks do not require:

- Docker or PostgreSQL.
- A running API or frontend development server.
- Free application ports such as `8000` or `5173`.
- A populated `.env` file or a provisioned database.

Backend tests override database dependencies and use in-memory SQLite or fakes. Frontend tests run in jsdom and mock network requests. Each command exits when complete and does not leave an application server listening on a port.

## Expected Result

A successful run prints three completed stages and ends with:

```text
All quality checks passed:
- Backend pytest suite
- Frontend Vitest suite
- Frontend production build
```

Pytest and Vitest print their own test counts. The build prints the generated bundle summary. Any nonzero exit code stops the runner and identifies the failed command.

## Limitations

- SQLite and database fakes do not prove PostgreSQL-specific triggers, constraints, transaction locking, or concurrent behavior.
- Mocked frontend `fetch` calls do not prove live frontend-to-API integration or deployed network behavior.
- There is no live PostgreSQL/API/frontend integration test in this runner.
- No coverage threshold is configured, so a passing run does not establish a required percentage of code coverage.
- The production build proves compilation and bundling only; it does not add behavioral test coverage.

## Troubleshooting

| Failure | Action |
|---|---|
| Backend virtual-environment Python is missing | Create `backend/.venv` with Python 3.11+ and install `backend[test]` as described in the root README. |
| Backend tests are missing | Confirm the checkout contains `backend/tests` and that the command is running against the repository root. |
| `frontend/package.json` is missing | Confirm the repository checkout is complete. |
| npm is not available | Install Node.js 22 with npm, then open a new PowerShell session so `npm.cmd` is on `PATH`. |
| Pytest reports import or package errors | Reinstall the existing backend test dependencies into `backend/.venv`; the runner does not repair environments. |
| Vitest or Vite cannot resolve a package | Install the locked frontend dependencies with `npm --prefix frontend ci`. |
| A suite or build fails | Read the first failing command's output, fix that failure, and rerun the runner. Later stages intentionally do not execute after a failure. |

If the repository backend environment is unavailable, point the runner to a clean external environment; relative paths are resolved from the repository root, and absolute paths are accepted:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\test.ps1 -BackendPython "C:\path\to\clean-venv\Scripts\python.exe"
```
