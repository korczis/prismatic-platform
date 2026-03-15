# AI Drift HR Ingestion E2E Test - Flow Diagram

## High-Level Test Flow

```
┌────────────────────────────────────────────────────────────────────────────┐
│                         PLAYWRIGHT E2E TEST                                │
│                  AI Drift HR Ingestion Workflow                            │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ STEP 1: Navigate to Control Tower Dashboard                               │
│ ────────────────────────────────────────────────────────────────────────── │
│ URL: http://localhost:4003/control-tower                                  │
│ Action: page.goto()                                                        │
│ Verification: Page title contains "Control Tower" or "Dashboard"          │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ STEP 2: Navigate to HR Ingestion Page                                     │
│ ────────────────────────────────────────────────────────────────────────── │
│ URL: http://localhost:4003/control-tower/ingestion                        │
│ Action: Click navigation link OR direct goto()                            │
│ Verification: Ingestion form visible                                      │
│ Screenshot: hr-ingestion-page.png                                         │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ STEP 3: Upload CSV File                                                    │
│ ────────────────────────────────────────────────────────────────────────── │
│ File: ai_drift_standalone/test_data/hr_demo_100.csv                       │
│ Action: fileInput.setInputFiles(HR_DEMO_FILE)                             │
│ Verification: File input contains file                                    │
│ Records: 100 (EMP001-EMP100)                                              │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ STEP 4: Submit Ingestion Request                                          │
│ ────────────────────────────────────────────────────────────────────────── │
│ Action: submitButton.click()                                               │
│ Wait: Response listener for POST /api/v1/ai_drift/hr/ingest              │
│ Timeout: 60 seconds                                                        │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ STEP 5: Wait for API Response                                             │
│ ────────────────────────────────────────────────────────────────────────── │
│ Endpoint: POST /api/v1/ai_drift/hr/ingest                                 │
│ Expected Status: HTTP 200                                                 │
│ Response Format:                                                           │
│   {                                                                        │
│     "run_id": "550e8400-e29b-41d4-a716-446655440000",                     │
│     "records_processed": 100,                                              │
│     "drift_detected": true/false,                                          │
│     "artifact_path": "/artifacts/runs/550e8400.json",                     │
│     "status": "completed"                                                  │
│   }                                                                        │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ STEP 6: Extract run_id from Response                                      │
│ ────────────────────────────────────────────────────────────────────────── │
│ Function: extractIngestionData(responseBody)                              │
│ Handles:                                                                   │
│   - Direct response: { run_id, ... }                                      │
│   - Nested in 'data': { data: { run_id, ... } }                          │
│   - Nested in 'result': { result: { run_id, ... } }                      │
│   - ID field: { id, ... }                                                 │
│ Verification: run_id is valid UUID                                        │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ STEP 7: Validate Response Data                                            │
│ ────────────────────────────────────────────────────────────────────────── │
│ Assertions:                                                                │
│   ✓ response.status === 200                                               │
│   ✓ ingestionResponse.run_id !== null                                     │
│   ✓ ingestionResponse.records_processed === 100                           │
│   ✓ ingestionResponse.status is defined                                   │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ STEP 8: Navigate to Run Detail Page                                       │
│ ────────────────────────────────────────────────────────────────────────── │
│ URL: http://localhost:4003/control-tower/runs/{run_id}                    │
│ Action: page.goto(runDetailUrl)                                           │
│ Retry: If first attempt fails, wait 2s and retry                          │
│ Screenshot: hr-run-detail.png                                             │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ STEP 9: Validate Records Processed Count                                  │
│ ────────────────────────────────────────────────────────────────────────── │
│ Selector: text=/records.*processed/i                                      │
│ Expected: "100" or EXPECTED_RECORD_COUNT visible in page content          │
│ Verification: Page contains "100"                                         │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ STEP 10: Validate Drift Analysis Section                                  │
│ ────────────────────────────────────────────────────────────────────────── │
│ Selectors:                                                                 │
│   - text=/drift/i                                                          │
│   - [data-testid*="drift"]                                                 │
│   - .drift-section                                                         │
│   - #drift-analysis                                                        │
│ Verification: At least one drift-related element exists                   │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ STEP 11: Validate Artifact Path (Optional)                                │
│ ────────────────────────────────────────────────────────────────────────── │
│ If artifact_path in response:                                             │
│   - Search for artifact path in page                                      │
│ Else:                                                                      │
│   - Look for artifact section: text=/artifact/i                           │
│ Verification: Artifact information present (if applicable)                │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ STEP 12: Validate Success State                                           │
│ ────────────────────────────────────────────────────────────────────────── │
│ Selectors:                                                                 │
│   - text=/success/i                                                        │
│   - .success                                                               │
│   - [data-testid*="success"]                                               │
│   - .badge-success                                                         │
│ Screenshot: hr-ingestion-complete.png                                     │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│                         ✅ TEST PASSED                                     │
│                                                                            │
│ Results:                                                                   │
│   ✓ All 12 steps completed successfully                                   │
│   ✓ HTTP 200 response received                                            │
│   ✓ run_id captured and validated                                         │
│   ✓ 100 records processed                                                 │
│   ✓ Drift analysis section found                                          │
│   ✓ Success indicators present                                            │
│   ✓ Screenshots captured                                                  │
│   ✓ Console logs generated                                                │
│                                                                            │
│ 🎉 HR Ingestion E2E Test PASSED - All validations successful             │
└────────────────────────────────────────────────────────────────────────────┘
```

## Parallel Test Scenarios

```
┌───────────────────────────────────────────────────────────────┐
│              TEST SCENARIO MATRIX                             │
├───────────────────────────────────────────────────────────────┤
│                                                               │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │ Test 1: Complete HR Ingestion Workflow                 │ │
│  │ Duration: ~60-90 seconds                                │ │
│  │ Status: Main E2E happy path                             │ │
│  └─────────────────────────────────────────────────────────┘ │
│                                                               │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │ Test 2: Missing File Upload Validation                 │ │
│  │ Duration: ~5 seconds                                    │ │
│  │ Status: Error handling validation                       │ │
│  └─────────────────────────────────────────────────────────┘ │
│                                                               │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │ Test 3: Loading State During Ingestion                 │ │
│  │ Duration: ~8 seconds                                    │ │
│  │ Status: UI responsiveness validation                    │ │
│  └─────────────────────────────────────────────────────────┘ │
│                                                               │
│  Total: 3 tests running in parallel on 3 workers             │
│  Total Duration: ~105 seconds                                 │
│                                                               │
└───────────────────────────────────────────────────────────────┘
```

## Backend Integration Flow

```
┌────────────────────────────────────────────────────────────────────────────┐
│                    FRONTEND (Playwright Test)                              │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    │ HTTP POST
                                    │ /api/v1/ai_drift/hr/ingest
                                    │ Content-Type: multipart/form-data
                                    │ File: hr_demo_100.csv
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│               PHOENIX API CONTROLLER (port 4003)                           │
│ ────────────────────────────────────────────────────────────────────────── │
│ Module: AiDriftWeb.Api.V1.HrController                                     │
│ Action: ingest/2                                                           │
│                                                                            │
│ 1. Validate file upload                                                    │
│ 2. Parse CSV file (100 records)                                           │
│ 3. Validate data format                                                    │
│ 4. Create ingestion run                                                    │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│                   CORE BUSINESS LOGIC                                      │
│ ────────────────────────────────────────────────────────────────────────── │
│ Module: AiDrift.HR.Ingestion                                               │
│                                                                            │
│ 1. Process each record (EMP001-EMP100)                                    │
│ 2. Extract decision metadata                                              │
│ 3. Store in PostgreSQL                                                     │
│ 4. Trigger drift detection pipeline                                       │
│ 5. Generate artifacts                                                      │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│                    DRIFT DETECTION ENGINE                                  │
│ ────────────────────────────────────────────────────────────────────────── │
│ Module: AiDrift.Detection                                                  │
│                                                                            │
│ 1. Statistical analysis (Kolmogorov-Smirnov, Chi-Square, etc.)           │
│ 2. Calculate drift score                                                  │
│ 3. Generate drift report                                                  │
│ 4. Store analysis results                                                 │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│                   DATABASE PERSISTENCE                                     │
│ ────────────────────────────────────────────────────────────────────────── │
│ PostgreSQL Tables:                                                         │
│   - ai_drift_runs (run_id, status, created_at, ...)                      │
│   - ai_drift_hr_records (emp_id, decision, timestamp, ...)               │
│   - ai_drift_analysis_results (run_id, drift_score, ...)                 │
│   - ai_drift_artifacts (run_id, path, type, ...)                         │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    │ HTTP 200 OK
                                    │ Content-Type: application/json
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│                      API RESPONSE                                          │
│ ────────────────────────────────────────────────────────────────────────── │
│ {                                                                          │
│   "run_id": "550e8400-e29b-41d4-a716-446655440000",                       │
│   "records_processed": 100,                                                │
│   "drift_detected": true,                                                  │
│   "drift_score": 0.342,                                                    │
│   "artifact_path": "/artifacts/runs/550e8400.json",                       │
│   "status": "completed",                                                   │
│   "created_at": "2026-03-14T12:36:42Z"                                    │
│ }                                                                          │
└────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│               PLAYWRIGHT TEST (Validation)                                 │
│ ────────────────────────────────────────────────────────────────────────── │
│ ✓ Extract run_id                                                          │
│ ✓ Validate records_processed === 100                                      │
│ ✓ Navigate to /control-tower/runs/{run_id}                               │
│ ✓ Validate page content                                                   │
│ ✓ Screenshot evidence                                                     │
└────────────────────────────────────────────────────────────────────────────┘
```

## Error Handling Flow

```
┌────────────────────────────────────────────────────────────────┐
│                    ERROR SCENARIOS                             │
├────────────────────────────────────────────────────────────────┤
│                                                                │
│  Scenario 1: Missing File Upload                              │
│  ┌──────────────────────────────────────────────────────────┐ │
│  │ Action: Submit without file                              │ │
│  │ Expected: Error message OR button disabled               │ │
│  │ Validation: Graceful handling                            │ │
│  └──────────────────────────────────────────────────────────┘ │
│                                                                │
│  Scenario 2: API Timeout                                      │
│  ┌──────────────────────────────────────────────────────────┐ │
│  │ Trigger: Response > 60 seconds                           │ │
│  │ Expected: Timeout error                                  │ │
│  │ Validation: Error screenshot captured                    │ │
│  └──────────────────────────────────────────────────────────┘ │
│                                                                │
│  Scenario 3: Navigation Failure                               │
│  ┌──────────────────────────────────────────────────────────┐ │
│  │ Trigger: Route not found                                 │ │
│  │ Expected: Retry with fallback                            │ │
│  │ Validation: Retry logic executed                         │ │
│  └──────────────────────────────────────────────────────────┘ │
│                                                                │
│  Scenario 4: Invalid Response Format                          │
│  ┌──────────────────────────────────────────────────────────┐ │
│  │ Trigger: run_id not in response                          │ │
│  │ Expected: Multiple format handlers tried                 │ │
│  │ Validation: Extraction function handles all formats      │ │
│  └──────────────────────────────────────────────────────────┘ │
│                                                                │
└────────────────────────────────────────────────────────────────┘
```

## Test Artifacts

```
┌────────────────────────────────────────────────────────────────┐
│                   GENERATED ARTIFACTS                          │
├────────────────────────────────────────────────────────────────┤
│                                                                │
│  Screenshots (test-results/)                                   │
│  ┌──────────────────────────────────────────────────────────┐ │
│  │ • hr-ingestion-page.png         (Form page)             │ │
│  │ • hr-run-detail.png             (Detail page)           │ │
│  │ • hr-ingestion-complete.png     (Final state)           │ │
│  │ • hr-ingestion-error.png        (Error state, if fails) │ │
│  └──────────────────────────────────────────────────────────┘ │
│                                                                │
│  HTML Report (playwright-report/)                              │
│  ┌──────────────────────────────────────────────────────────┐ │
│  │ • index.html                    (Interactive report)    │ │
│  │ • trace.zip                     (Trace files)           │ │
│  └──────────────────────────────────────────────────────────┘ │
│                                                                │
│  JSON Results (test-results/)                                  │
│  ┌──────────────────────────────────────────────────────────┐ │
│  │ • results.json                  (Machine-readable)      │ │
│  └──────────────────────────────────────────────────────────┘ │
│                                                                │
│  Console Logs                                                  │
│  ┌──────────────────────────────────────────────────────────┐ │
│  │ • Step-by-step progress                                 │ │
│  │ • Validation checkpoints                                │ │
│  │ • Error messages                                        │ │
│  │ • Performance metrics                                   │ │
│  └──────────────────────────────────────────────────────────┘ │
│                                                                │
└────────────────────────────────────────────────────────────────┘
```

---

**Last Updated**: 2026-03-14
**Test Framework**: Playwright 1.48.0
**Target Server**: AI Drift Standalone (port 4003)
