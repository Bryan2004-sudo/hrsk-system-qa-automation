# Phase 5.1 test plan

Scope: isolated project `hrsk-qa-phase51`, local port 8084, synthetic DB `hrsk_phase51_db`. Prior Phase 5 evidence and threshold definitions retained. PHP application logic remains identical; runtime, Apache config and QA instrumentation change. The objective is to validate fixes for BUG-018–023, investigate PERF-001/002, and prevent QA-001 from producing a misleading pass.

| Gate | Acceptance | Evidence |
|---|---|---|
| Runtime | PHP 8.4.28+ in 8.4; Composer requirements satisfied | environment JSON, regression HARD-02, Trivy |
| Headers | CSP, frame deny, nosniff and reduced disclosure on public, unauthorized, OPTIONS, 404 | 4 HARD-01 cases; ZAP |
| Regression | All applicable 156 API cases pass; Google skip explicitly recorded | HTML/JUnit/console |
| Database | Controlled outage returns sanitized 503 and recovery within 90s; data persists | REL-03 |
| ZAP | Complete fixed passive assessment, no unresolved high risks; review medium/low | HTML/JSON |
| Trivy | Both actual image IDs scanned; no unresolved applicable critical/high records | JSON, image IDs, scanner version; no suppression |
| Dependency | pip-audit and Composer audit complete; advisories and skipped/abandoned packages triaged | JSON, lock, freeze |
| Performance | Same aggregate thresholds: p95 <=1000ms, p99 <=2000ms, failed requests <=1%, all 5 operations; 2 valid runs per tier, stop escalation on failed gate | summaries, endpoint and request CSV/JSONL, HTML |
| QA infrastructure | Reconcile request event counts and Locust stats, no internal errors, completed export, resource samples | summary and console |

Performance investigation: correlate client request IDs with Apache duration (%D), UTC timestamps, client error types, resource samples and server errors. Endpoint-level results are reviewed separately from aggregate gate. Do not conclude resource contention or database bottlenecks without evidence. Same five workloads and weights as Phase 5; 5/25/50/100 simulated users. 200 disabled. Graceful shutdown, instrumentation, base OS/image and environment changes limit strict causal comparisons to the prior baseline. This increment deliberately does not change SQL or Apache worker counts without evidence. No performance improvement claimed.

Evidence: previous archives remain unchanged, identified by SHA-256. Keep each run's unique reports and environment identity. Re-run regression if application/runtime/dependencies are changed. Approval remains No-Go for production until outstanding risks and integration checks are accepted.
