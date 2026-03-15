# AI Drift HR Ingestion E2E Test Guide

## Overview

This test validates the complete HR ingestion pipeline from frontend file upload through backend processing to result visualization.

**Test File**: `tests/ai-drift/hr_ingestion.spec.ts`

## Prerequisites

### 1. AI Drift Standalone Server

The test requires the AI Drift standalone server to be running on **port 4003**.

```bash
# From ai_drift_standalone directory
cd /Users/linhnguyen/dev/prismatic-platform/ai_drift_standalone

# Start the server
mix phx.server

# Or use specific port
PORT=4003 mix phx.server
```

Verify server is running:
```bash
curl http://localhost:4003/control-tower
# Should return HTML response (200 OK)
```

### 2. Test Data File

The test uses the HR demo dataset located at:
```
ai_drift_standalone/test_data/hr_demo_100.csv
```

This file contains 100 HR decision records with the following structure:
- **EmpID**: Employee identifier (EMP001-EMP100)
- **DecisionDate**: ISO 8601 timestamp
- **Decision**: APPROVED or REJECTED

### 3. Database

Ensure the database is set up and migrations are run:

```bash
cd ai_drift_standalone
mix ecto.setup
# Or if already created:
mix ecto.migrate
```

### 4. Playwright Dependencies

Install Playwright browsers (if not already installed):

```bash
cd /Users/linhnguyen/dev/prismatic-platform/e2e-playwright
npm install
npx playwright install
```

## Running the Test

### Single Test Run

```bash
# From e2e-playwright directory
cd /Users/linhnguyen/dev/prismatic-platform/e2e-playwright

# Run the HR ingestion test
npx playwright test tests/ai-drift/hr_ingestion.spec.ts
```

### Run with UI Mode (Interactive)

```bash
npx playwright test tests/ai-drift/hr_ingestion.spec.ts --ui
```

### Run in Headed Mode (See Browser)

```bash
npx playwright test tests/ai-drift/hr_ingestion.spec.ts --headed
```

### Run Specific Test

```bash
# Run only the main E2E test
npx playwright test tests/ai-drift/hr_ingestion.spec.ts -g "should complete full HR ingestion"
```

### Debug Mode

```bash
npx playwright test tests/ai-drift/hr_ingestion.spec.ts --debug
```

## Test Scenarios

### Test 1: Complete HR Ingestion Workflow (Main Test)

**Flow**:
1. Navigate to Control Tower dashboard (`/control-tower`)
2. Navigate to HR ingestion page (`/control-tower/ingestion`)
3. Upload CSV file (`hr_demo_100.csv`)
4. Submit ingestion request
5. Wait for API response (`POST /api/v1/ai_drift/hr/ingest`)
6. Capture `run_id` from response
7. Navigate to run detail page (`/control-tower/runs/{run_id}`)
8. Validate processed records count (100)
9. Validate drift analysis section exists
10. Validate artifact path (if present)

**Expected Result**: ✅ PASS
- HTTP 200 response from ingestion API
- `run_id` is returned
- 100 records processed
- Drift analysis section visible
- Success indicators present

### Test 2: Missing File Upload Validation

**Flow**:
1. Navigate to ingestion page
2. Attempt to submit without uploading file
3. Verify error handling

**Expected Result**: ✅ PASS
- Error message displayed OR
- Submit button disabled OR
- No-op (graceful handling)

### Test 3: Loading State During Ingestion

**Flow**:
1. Navigate to ingestion page
2. Upload file
3. Click submit
4. Verify loading indicators appear

**Expected Result**: ✅ PASS
- Loading spinner/indicator visible during processing

## Test Output

### Console Logs

Successful test run will show:
```
✓ Control Tower dashboard loaded
✓ HR ingestion page loaded
✓ CSV file uploaded: .../hr_demo_100.csv
✓ Ingestion request submitted
✓ API response received: HTTP 200
✓ run_id captured: <uuid>
✓ Response validation passed
✓ Navigated to run detail page
✓ Records processed count validated: 100
✓ Drift analysis section found
✓ Artifact section found on page
✓ Success indicators found: <count>

🎉 HR Ingestion E2E Test PASSED - All validations successful
```

### Screenshots

The test generates screenshots in `test-results/`:
- `hr-ingestion-page.png` - Ingestion form page
- `hr-run-detail.png` - Run detail page
- `hr-ingestion-complete.png` - Final state
- `hr-ingestion-error.png` - Error state (if test fails)

### HTML Report

View detailed results:
```bash
npx playwright show-report
```

### JSON Results

Machine-readable results are saved to:
```
test-results/results.json
```

## Expected API Response Format

The test handles multiple response formats:

### Format 1: Direct Response
```json
{
  "run_id": "550e8400-e29b-41d4-a716-446655440000",
  "records_processed": 100,
  "drift_detected": true,
  "artifact_path": "/artifacts/runs/550e8400.json",
  "status": "completed"
}
```

### Format 2: Nested in 'data' Field
```json
{
  "data": {
    "run_id": "550e8400-e29b-41d4-a716-446655440000",
    "records_processed": 100,
    "drift_detected": true,
    "status": "completed"
  }
}
```

### Format 3: Nested in 'result' Field
```json
{
  "result": {
    "run_id": "550e8400-e29b-41d4-a716-446655440000",
    "count": 100,
    "status": "success"
  }
}
```

## Troubleshooting

### Test Times Out

**Problem**: Test times out waiting for API response

**Solutions**:
1. Verify server is running: `curl http://localhost:4003/control-tower`
2. Check server logs for errors
3. Verify database is accessible
4. Increase test timeout in `hr_ingestion.spec.ts` (currently 120 seconds)

### File Upload Fails

**Problem**: Cannot locate file upload input

**Solutions**:
1. Verify ingestion page route exists: `/control-tower/ingestion`
2. Check page HTML for file input element
3. Update `locateFileInput()` helper function with correct selector
4. Take screenshot to inspect page structure

### Navigation Fails

**Problem**: Cannot navigate to ingestion page

**Solutions**:
1. Verify Control Tower routes in Phoenix router
2. Check for authentication requirements
3. Update `navigateToHrIngestion()` helper with correct navigation pattern
4. Use direct URL: `http://localhost:4003/control-tower/ingestion`

### Run Detail Page Not Found

**Problem**: Cannot access `/control-tower/runs/{run_id}`

**Solutions**:
1. Verify route exists in Phoenix router
2. Check if `run_id` is valid UUID
3. Verify database has run record
4. Add retry logic with delay

### Response Format Mismatch

**Problem**: Cannot extract `run_id` from API response

**Solutions**:
1. Inspect API response in console logs
2. Update `extractIngestionData()` helper function
3. Add new response format handler
4. Check API documentation

## Test Configuration

### Timeouts

- **Test timeout**: 120 seconds (2 minutes)
- **API response timeout**: 60 seconds
- **Navigation timeout**: 30 seconds (from playwright.config.ts)
- **Action timeout**: 10 seconds (from playwright.config.ts)

### Retries

- **CI environment**: 2 retries
- **Local environment**: 0 retries

### Browsers

The test runs on all configured browsers:
- Chromium (Desktop Chrome)
- Firefox (Desktop Firefox)
- WebKit (Desktop Safari)
- Mobile Chrome (Pixel 5)
- Mobile Safari (iPhone 12)

To run on specific browser:
```bash
npx playwright test tests/ai-drift/hr_ingestion.spec.ts --project=chromium
```

## CI/CD Integration

### GitLab CI

Add to `.gitlab-ci.yml`:

```yaml
e2e:hr-ingestion:
  stage: test
  script:
    # Start AI Drift server in background
    - cd ai_drift_standalone
    - mix ecto.setup
    - PORT=4003 mix phx.server &
    - SERVER_PID=$!

    # Wait for server to start
    - sleep 10

    # Run Playwright test
    - cd ../e2e-playwright
    - npm ci
    - npx playwright install --with-deps chromium
    - npx playwright test tests/ai-drift/hr_ingestion.spec.ts --project=chromium

    # Cleanup
    - kill $SERVER_PID
  artifacts:
    when: always
    paths:
      - e2e-playwright/test-results/
      - e2e-playwright/playwright-report/
    expire_in: 7 days
  allow_failure: false
```

## Success Criteria

A successful test run must:
- ✅ Complete without errors
- ✅ Return HTTP 200 from ingestion API
- ✅ Extract valid `run_id` from response
- ✅ Validate 100 records processed
- ✅ Find drift analysis section on detail page
- ✅ Generate screenshots without errors
- ✅ Complete within 120 second timeout

## Development Notes

### Extending the Test

To add additional validations:

1. **Add new test case**:
```typescript
test('should handle large CSV files', async ({ page }) => {
  // Test implementation
});
```

2. **Add new helper function**:
```typescript
async function validateDriftScore(page: Page): Promise<number> {
  const scoreElement = await page.locator('[data-testid="drift-score"]');
  const scoreText = await scoreElement.textContent();
  return parseFloat(scoreText || '0');
}
```

3. **Add new assertion**:
```typescript
// Validate drift score is within valid range
const driftScore = await validateDriftScore(page);
expect(driftScore).toBeGreaterThanOrEqual(0);
expect(driftScore).toBeLessThanOrEqual(1);
```

### Best Practices

1. **Use data-testid attributes**: Add to LiveView templates for reliable selectors
2. **Wait for network idle**: Ensure page fully loads before assertions
3. **Take screenshots**: Capture visual evidence for debugging
4. **Log progress**: Use console.log for test flow visibility
5. **Handle retries**: Add retry logic for flaky network operations
6. **Clean up data**: Remove test data after test completion (if needed)

## Related Documentation

- [Playwright Documentation](https://playwright.dev)
- [AI Drift Standalone Guide](../../../ai_drift_standalone/README.md)
- [Control Tower Architecture](../../../ai_drift_standalone/HANDOFF_AI_DRIFT.md)
- [Existing AI Drift Tests](./analysis.spec.ts)

## Support

For issues or questions:
1. Check test output logs and screenshots
2. Review server logs in `ai_drift_standalone`
3. Verify API endpoints with `curl`
4. Run test in debug mode: `--debug`
5. Run test in headed mode: `--headed`
6. Open issue in GitLab with:
   - Test output
   - Screenshots
   - Server logs
   - Environment details
