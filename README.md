# HRSK | Final consolidated QA project

This independent synthetic-data environment combines advanced security/infrastructure hardening, performance and database reliability, Flutter UI integration testing, CI and portfolio reporting. No production deployment is implied. It uses **port 8085**, Docker project `hrsk-qa-final`, database `hrsk_final_db` and a separate named volume. Do not replace older QA folders or import real student data.

## One-command workflow (Windows)

Requirements: Docker Desktop running, Python 3.13+ (your existing Python 3.15 worked previously), enough storage and internet access for dependencies and image scans. For UI tests, install the current stable Flutter SDK (3.38.4 or newer as required by the supplied lock/dependencies), Google Chrome and a matching ChromeDriver on PATH. See https://docs.flutter.dev/install and https://docs.flutter.dev/testing/integration-tests#test-in-a-web-browser. Close unnecessary programs and stop older QA containers using `docker compose stop` from their own directories. Do not use `down -v`.

Extract the ZIP; open the inner `HRSK-Final-QA` directory containing `compose.yaml` and `RUN-ALL.ps1`.

```powershell
Get-ChildItem -Force
flutter --version
chromedriver --version
powershell -NoProfile -ExecutionPolicy Bypass -File .\RUN-ALL.ps1
```

The last command only bypasses execution policy for that PowerShell process. Review the short script before running. It installs Python dependencies into the local `.venv`, then builds, starts and tests the project. Missing Flutter/ChromeDriver does not prevent backend testing; UI stages are marked blocked. Do not run two copies simultaneously. Free tools are used; network downloads and GitHub Actions runner minutes are subject to service availability and account limits.

The run executes stages sequentially and captures logs under `reports/`. It continues independent stages after test failures, but refuses load escalation after a failing tier. It compares two 5-user host runs with two 5-user container-local runs even if a host performance gate fails. Only if both previous host repeats pass does it attempt 25, then 50, then 100. The unchanged thresholds are aggregate p95 <=1000ms, p99 <=2000ms, failure rate <=1%, five endpoints exercised, no internal runner/reporting issues. Performance results reflect a small synthetic dataset, four shared sessions and the local host, not production capacity. The container-local runner uses a fixed Docker network target and a temporary runner container; it does not send workload to an external server. No 200-user stress test is included.

At the end, look for `HRSK-Final-Results-<UTC timestamp>.zip` and upload it for evidence review. A nonzero exit means at least one required stage did not pass, including skipped tiers or missing UI prerequisites. A zero exit is not automatic production sign-off. Existing reports are moved into `reports-archive/` before a new run. Earlier phases stay untouched. The final database is reset between API tests and before UI tests, and one outage test intentionally stops and restarts it. Do not interrupt a database stop/start test; if interrupted, run `docker compose up -d db api` from this folder.

## Manual commands for troubleshooting or individual tests

```powershell
docker compose pull db
docker compose build --pull api
docker compose up -d --wait db api
.\.venv\Scripts\python.exe -m tools.preflight
.\.venv\Scripts\python.exe -m pytest checks -q
.\.venv\Scripts\python.exe -m pytest --collect-only -q
.\.venv\Scripts\python.exe -m pytest --run-final --allow-outage -v --html=reports/final-regression.html --self-contained-html --junitxml=reports/final-regression.xml
```

For independent scanners or load repetitions, archive existing same-name reports first. `tools.run_load` refuses overwrite. `tools.run_zap` and `tools.run_trivy` refuse existing scan artifacts. For a container-local diagnostic, first build `docker compose --profile load build load` and use `--container` for both `run_load` and `analyze_load`.

```powershell
.\.venv\Scripts\python.exe -m tools.run_zap
.\.venv\Scripts\python.exe -m tools.run_trivy
.\.venv\Scripts\python.exe -m tools.run_audits
.\.venv\Scripts\python.exe -m tools.run_load --users 5 --repeat 1
.\.venv\Scripts\python.exe -m tools.analyze_load --users 5 --repeat 1
```

## Flutter scope

The `flutter_app/` folder is an adapted copy of the original outer Flutter app (not the nested obsolete Firebase project). It uses a local API URL, in-memory bearer sessions, authenticated requests and logout, role selection checks, and a local font fallback to avoid network-dependent tests. The old mock credential manager and unused Firebase screen are excluded; the original source ZIP remains unchanged. The OAuth client ID from the original HTML has been removed from this public QA copy. The backend Google authentication implementation remains, but live Google UI sign-in/linking is **not implemented or verified in this copy**. The backend Google negative test is expected to skip without `HRSK_GOOGLE_CLIENT_ID`.

Widget tests: portal selection and required login fields. E2E: student assignment filtering and logout/revocation, parent linked child/subject, teacher and superadmin dashboard navigation, pending user rejection, wrong portal rejection. This is a limited real UI-to-API suite, not exhaustive frontend coverage. Admin enrollment/faculty forms in the original were no-op; this copy explicitly labels them unconnected. Parent assignment feed currently conflicts with backend authorization; dynamic school-year discovery, all grade/assignment mutation UIs, registration and Google flows remain backlog. No real data or personal OAuth credentials should be used. This is a separate QA client, not a release-ready replacement for the original mobile app.

Manual local browser tests (separate terminal for ChromeDriver):

```powershell
cd flutter_app
flutter pub get
flutter test
flutter build web --dart-define=HRSK_API_BASE=http://127.0.0.1:8085/hrsk_api
chromedriver --port=4444
```

In another terminal in `flutter_app`:

```powershell
flutter drive -d web-server --web-hostname=127.0.0.1 --web-port=7357 --driver=test_driver/integration_test.dart --target=integration_test/portal_test.dart
```

The default CORS allowlist contains only `http://127.0.0.1:7357` and `http://localhost:7357` for this local QA browser. The API CSP does not apply to the separate Flutter host. CI uses Linux desktop integration tests via Xvfb, plus a separate Flutter web build, so it does not claim browser E2E was performed in CI.

## GitHub Actions and portfolio

The root `.github/workflows/qa.yml` runs on pushes, pull requests and manual dispatch. It builds the isolated stack, runs offline checks and API regression, compiles Flutter web, runs Flutter widget tests and Linux integration tests, uploads reports even on failure, and stops the stack. Extended ZAP/Trivy/audit/performance stages run via the local full runner (shared hosted runner timing is not a release benchmark). Workflow action tags and stable Flutter channel are not immutable pins; record resolved versions and pin audited commits before production use. GitHub's public repo Actions availability and private repository usage limits depend on your account.

Recommended: create a **new, empty GitHub repository** such as `hrsk-qa-automation` and review the source before pushing. Do not force-push to the original HRSK repo. Do not publish real data, original SQL exports, logs with secrets, or raw tokens. The ignore file excludes reports and archives. The prior evidence manifest contains SHA-256 fingerprints rather than raw historical logs; keep the original ZIPs privately. Publish reviewed, sanitized evidence only. Review school branding/asset publication permissions first.

```powershell
git init -b main
git add .
git diff --cached --stat
git commit -m "Add consolidated HRSK QA automation and CI"
git remote add origin https://github.com/YOUR-USERNAME/hrsk-qa-automation.git
git push -u origin main
```

Replace the URL with the actual empty repo URL. Check the Actions tab and download the `hrsk-qa-<run_id>` artifact. Do not claim CI passed until a real run completes.

## Evidence and acceptance

- `docs/FINAL_QA_REPORT.md`: verified historical metrics, scope, risks, and pending final run.
- `docs/FINAL_TEST_PLAN.md`: final quality gates and test inventory.
- `docs/FINAL_TRACEABILITY.csv`: retained 156 API test identifiers and new UI/tool check groups.
- `docs/PRIOR_EVIDENCE.json`: original archive SHA-256 fingerprints. Historical Phase 5.1 documents are labeled as such.
- `reports/FINAL_EXECUTION_SUMMARY.md` and `reports/run-summary.json`: automatically generated stage outcomes; API, scanner, Locust and Flutter logs retained.

No actual final runtime results have been generated in the preparation environment. Security fixes, vulnerability scan identity, latency, Flutter builds and CI must be validated on the local/hosted environment. Do not change thresholds or suppress findings to obtain a green badge.
