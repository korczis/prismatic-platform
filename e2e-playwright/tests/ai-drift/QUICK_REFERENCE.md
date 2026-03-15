# AI Drift HR Ingestion E2E Test - Quick Reference Card

## ⚡ Quick Commands

### Run Test (Choose One)

```bash
# Method 1: NPM script (recommended)
cd /Users/linhnguyen/dev/prismatic-platform/e2e-playwright
npm run test:hr-ingestion

# Method 2: Automated script (auto-setup)
cd /Users/linhnguyen/dev/prismatic-platform/e2e-playwright/tests/ai-drift
./run_hr_ingestion_test.sh

# Method 3: Direct Playwright
cd /Users/linhnguyen/dev/prismatic-platform/e2e-playwright
npx playwright test tests/ai-drift/hr_ingestion.spec.ts
```

### View Results

```bash
# HTML report
npx playwright show-report

# Screenshots
open test-results/hr-ingestion-complete.png
```

---

## 📋 Prerequisites Checklist

```bash
# 1. Server running?
curl http://localhost:4003/control-tower
# Expected: HTML response (200 OK)

# 2. Test data exists?
ls -l ai_drift_standalone/test_data/hr_demo_100.csv
# Expected: File exists (3.7K)

# 3. Playwright installed?
npx playwright --version
# Expected: Version 1.48.0 or later
```

---

## 🎯 Test Execution Modes

| Mode | Command | Use Case |
|------|---------|----------|
| **Headless** | `npm run test:hr-ingestion` | CI/CD, fast execution |
| **Headed** | `npm run test:hr-ingestion:headed` | Visual debugging |
| **Debug** | `npx playwright test ... --debug` | Step-through debugging |
| **UI Mode** | `npx playwright test ... --ui` | Interactive exploration |

---

## 📊 Expected Results

### Success Output

```
Running 3 tests using 3 workers
  ✓  should complete full HR ingestion workflow (92s)
  ✓  should handle missing file upload (5s)
  ✓  should display loading state (8s)

  3 passed (105s)
```

### Key Metrics

- **Test Duration**: ~105 seconds total
- **HTTP Response**: 200 OK
- **Records Processed**: 100
- **Screenshots**: 3-4 files
- **Test Timeout**: 120 seconds max

---

## 🔧 Common Issues & Quick Fixes

### Issue: Server Not Running

```bash
# Quick Fix
cd ai_drift_standalone
PORT=4003 mix phx.server
```

### Issue: Test Fails at Upload

```bash
# Debug with visible browser
npm run test:hr-ingestion:headed

# Check console for specific error
# Likely: Element selector changed or route missing
```

### Issue: run_id Not Found

```bash
# Check API response format
# Update extractIngestionData() function if needed
# See: hr_ingestion.spec.ts line ~340
```

---

## 📂 File Locations

| File | Purpose | Location |
|------|---------|----------|
| **Test** | Main E2E test | `tests/ai-drift/hr_ingestion.spec.ts` |
| **Guide** | Comprehensive docs | `tests/ai-drift/HR_INGESTION_TEST_GUIDE.md` |
| **Runner** | Automated script | `tests/ai-drift/run_hr_ingestion_test.sh` |
| **Summary** | Implementation report | `tests/ai-drift/HR_INGESTION_TEST_SUMMARY.md` |
| **Diagram** | Visual flow | `tests/ai-drift/TEST_FLOW_DIAGRAM.md` |
| **Data** | Test CSV | `../../../ai_drift_standalone/test_data/hr_demo_100.csv` |

---

## 🎬 Test Flow (One-Liner)

```
Dashboard → Ingestion Page → Upload CSV → Submit → API Response → Extract run_id → Detail Page → Validate
```

---

## 🧪 Test Scenarios

1. **Complete Workflow** - Full E2E happy path (90s)
2. **Missing File** - Error handling validation (5s)
3. **Loading State** - UI responsiveness check (8s)

---

## 📸 Screenshots Generated

- `hr-ingestion-page.png` - Form page
- `hr-run-detail.png` - Run detail page
- `hr-ingestion-complete.png` - Final success state
- `hr-ingestion-error.png` - Error state (if test fails)

---

## 🚀 CI/CD Integration

```yaml
# .gitlab-ci.yml snippet
e2e:hr-ingestion:
  script:
    - cd e2e-playwright
    - npm ci
    - npx playwright install --with-deps chromium
    - npx playwright test tests/ai-drift/hr_ingestion.spec.ts
  artifacts:
    paths:
      - e2e-playwright/test-results/
```

---

## 🎓 Learning Resources

- **Full Guide**: `HR_INGESTION_TEST_GUIDE.md`
- **Flow Diagram**: `TEST_FLOW_DIAGRAM.md`
- **Implementation Summary**: `HR_INGESTION_TEST_SUMMARY.md`
- **Playwright Docs**: https://playwright.dev
- **Example Test**: `analysis.spec.ts`

---

## 💡 Pro Tips

1. **Use headed mode first**: `npm run test:hr-ingestion:headed`
2. **Check screenshots**: Visual evidence helps debugging
3. **Read console logs**: Step-by-step progress tracked
4. **Verify server logs**: Check Phoenix logs for errors
5. **Use UI mode**: Interactive exploration with `--ui`

---

## ⚠️ Important Notes

- **Server must be running** on port 4003 before test
- **Test is NOT mocked** - uses real backend
- **Database must be migrated**: `mix ecto.setup`
- **Test timeout**: 120 seconds (2 minutes)
- **Retries**: 0 local, 2 on CI

---

## 🆘 Emergency Commands

```bash
# Start server
cd ai_drift_standalone && PORT=4003 mix phx.server

# Reset database
cd ai_drift_standalone && mix ecto.reset

# Reinstall Playwright browsers
cd e2e-playwright && npx playwright install

# Force clean and rerun
cd e2e-playwright && rm -rf test-results && npm run test:hr-ingestion
```

---

## ✅ Success Checklist

- [ ] Server running on port 4003
- [ ] Database migrated
- [ ] Test data file exists
- [ ] Playwright installed
- [ ] Test passes (3/3)
- [ ] Screenshots generated
- [ ] No console errors
- [ ] All validations pass

---

**Quick Start**: `npm run test:hr-ingestion`
**Full Docs**: See `HR_INGESTION_TEST_GUIDE.md`
**Last Updated**: 2026-03-14
