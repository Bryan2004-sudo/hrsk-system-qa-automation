# Consolidated final test plan

Scope: disposable API and adapted Flutter QA client, synthetic database only. Retain 156 API cases from Phase 5.1, including 17 extended security/reliability cases and 5 hardening cases. The 18 separate offline framework cases verify parser thresholds and scan identity logic. Add two Flutter widget cases and six Flutter E2E cases. Do not sum these into one Pytest count.

| Gate | Acceptance / evidence |
|---|---|
| API regression | All 156 accounted for; no failures/errors; explicitly justified Google skip only. Preserve JUnit and HTML. |
| Infrastructure | PHP 8.4 runtime, Apache headers, fresh MariaDB 10.11 build, multi-stage API image with dev toolchain removed; compare installed package and runtime evidence. |
| Security | Passive ZAP fixed 13 request scope, no unresolved alerts; Trivy scans actual images and matches ordered filesystem layers to saved config; no unresolved applicable critical/high findings. Scanner counts do not prove exploitability. Python/Composer audit results reviewed. |
| Reliability | Outage controlled stop/restart, persisted grades, concurrent write assertions pass. This does not verify crash recovery or backup restoration. |
| Performance | Two runs per host tier at 5, 25, 50, 100, sequential escalation; two 5-user container-local diagnostics. Existing numeric thresholds retained; no execution issues. Compare client and Apache and PDO intervals (prepare/execute only, excludes fetch timing). Correlation gap is not a direct network measurement. |
| UI | Flutter web builds; 2 widget cases and 6 integration cases pass on specified target. Browser local and desktop CI are distinct target types. |
| CI | Actual workflow run succeeds and evidence artifact can be downloaded. |
| Release | No automatic production approval; explicit risk review, official grading rules, live Google sign-in, complete UI workflow coverage and production config/data migration remain required. |

Phase 5.1 performance baseline was not fully accepted (5-user threshold failed, only one run per tier, no new 100-user test). Phase 5.1 scan had 305 critical/high package-advisory findings. New image remediation is not assumed successful without actual scans. No SQL/index tuning was made without confirmed cause. 
