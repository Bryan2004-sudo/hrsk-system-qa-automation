# HRSK QA portfolio case study — historical evidence and final acceptance record

**Status:** consolidated package prepared; final local run and GitHub Actions execution pending. No production release approval.

## Verified historical results

| Run | Passed | Failed | Skipped | Evidence |
|---|---:|---:|---:|---|
| Smoke | 6 | 0 | 0 | User's HTML screenshot (not raw archive here) |
| Phase 3 original API | 65 | 35 | 0 | HRSK-Phase3-Results.zip, phase3-baseline.xml |
| Phase 4 remediation | 133 | 0 | 1 | HRSK-Phase4-Results.zip, phase4-regression.xml |
| Phase 5.1 | 155 | 0 | 1 | HRSK-Phase51-Results.zip, phase51-regression.xml |

The baseline and Phase 4/5.1 XML contain the same 100 original test identifiers. All 35 initially failing cases passed in Phase 5.1; 65 initially passing cases remained passing. Authenticated fixtures were adapted as the API contract changed. The same skip is Google configuration-dependent. The Phase 5.1 passive ZAP report contained zero alert groups (13 endpoints; unauthenticated only), compared with six reported previously. The Phase 5.1 performance evidence showed 4,399 requests with no failures across 5, 25 and 50 users; the 5-user gate failed. The 50-user workload p95 160ms/p99 1500ms passed the aggregate gate in one run. Phase 5.1 Trivy reported 3,174 package-advisory findings including 305 critical/high; exact identity required further verification. No production capacity or universal security claim is justified.

## Final changes and evidence expected

- Multi-stage PHP build, remove compiler/header toolchain, apply Debian package upgrades, pull refreshed MariaDB 10.11 image. Composer lock preserved. No database query optimization without evidence.
- Trivy checks saved image config digest and ordered DiffIDs; scanner layer mismatch fails closed. No advisory suppression.
- Correlated PHP/PDO connect and prepare/execute timings, Apache times, Locust request durations and transport exceptions; container-local comparison. These measures have different boundaries and do not alone identify causality.
- Adapt original Flutter screens for bearer-authenticated local API, test representative UI journeys. Google UI, parent assignments, no-op admin forms, school-year discovery, all write flows and official grading acceptance remain outside verified UI scope.
- GitHub Actions workflow ready, unexecuted. Full local runner produces an evidence archive and explicit gate states. Prior ZIP files kept separately; SHA-256 fingerprints included.

## Current defect state / risk register

| ID | Status at package preparation |
|---|---|
| BUG-001–017 | Prior linked retests passed; retain regression |
| BUG-018, INFRA-001 | Upgraded runtime previously; multi-stage image prepared; new scan and applicability review pending |
| BUG-019–023 | Prior passive retest passed; repeat |
| PERF-001 | Intermittent latency open; instrumented retest pending |
| PERF-002 | 100-user transport failures not yet reproduced or resolved |
| QA-001 | Prior synchronous export passed three observed runs; repeat |
| QA-002 | Config/layer identity checks prepared; runtime validation pending |
| UI-001 | Original parent assignment UI incompatible with protected student-only API |
| UI-002 | Original superadmin enrollment/faculty forms no-op; labeled unconnected |
| UI-003 | Google UI flow and live OAuth verification not implemented |
| UI-004 | School year selection limited to synthetic QA school year; dynamic discovery pending |

## Résumé wording supported by existing evidence

Designed and executed a risk-based API QA framework for a Flutter/PHP/MariaDB grading system with Pytest and Docker. Improved a 100-case baseline from 65% to 100% passing after remediation; expanded regression inventory to 156 cases (155 passed, one configuration-dependent skip). Performed passive security scanning, dependency and container vulnerability assessment, load testing and database outage recovery; documented defects, traceability and release risks. A consolidated Flutter/CI suite was prepared; claim execution only after actual reports confirm it.

Do not publish raw test reports without reviewing for credentials and personal information. Keep the historical reports unchanged; use the new execution summary as an append-only record.
