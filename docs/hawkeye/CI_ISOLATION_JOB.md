# HAWKEYE CI Isolation Job Documentation

## Overview

The `hawkeye:isolation` GitLab CI job ensures that HAWKEYE (Visitor Intelligence) maintains proper isolation and independence from the main Prismatic platform. This job runs automatically when Hawkeye-related files are modified.

## CI Job Configuration

**Location**: `.gitlab-ci/test.yml`

**Job Name**: `hawkeye:isolation`

**Stage**: `test`

## Job Details

```yaml
hawkeye:isolation:
  stage: test
  extends:
    - .elixir_base     # Base Elixir configuration
    - .cache_deps      # Dependency caching
  script:
    - echo "🎯 HAWKEYE Isolation Verification"
    - echo "Verifying Visitor Intelligence isolation boundaries..."
    - mix hawkeye.isolation.verify
    - echo "✅ Isolation verification complete"
```

## Trigger Conditions

The job runs when changes are detected in:

1. **Hawkeye Apps**: `apps/prismatic_hawkeye*/**/*`
   - All Hawkeye-specific applications
   - Including web, core, and any future Hawkeye modules

2. **Legacy Redirect Controller**: `apps/prismatic_web/lib/prismatic_web/controllers/legacy_redirect_controller.ex`
   - Critical for routing compatibility
   - Ensures legacy routes work correctly

3. **Main Router**: `apps/prismatic_web/lib/prismatic_web/router.ex`
   - Verifies routing isolation
   - Prevents route conflicts

4. **Hawkeye Scripts**: `scripts/hawkeye/*`
   - Deployment and verification scripts
   - Testing utilities

5. **Configuration**: `config/*`
   - Environment-specific settings
   - Application configuration

## What It Tests

The job runs `mix hawkeye.isolation.verify` which executes three test suites:

1. **Hawkeye Router Invariants** (6 tests)
   - Verifies Hawkeye-specific routes work correctly
   - Tests route isolation from main platform

2. **Prismatic Compatibility** (8 tests)
   - Ensures legacy routes still function
   - Verifies no regression in existing functionality

3. **Coupling Guard** (1 test)
   - Detects unwanted dependencies
   - Ensures hard isolation is maintained

## Job Behavior

- **Pass Requirement**: ALL tests must pass (no failures allowed)
- **Artifacts**:
  - JUnit test results: `_build/test/hawkeye-isolation-results.xml`
  - Detailed report: `_build/test/hawkeye-isolation-report.txt`
- **Failure Mode**: Job fails immediately on any test failure
- **Cache Strategy**: Uses minimal, stable dependency caching

## Local Testing

To test the CI job locally:

```bash
# Run the verification
mix hawkeye.isolation.verify

# Or use the test script
./scripts/hawkeye/test-ci-isolation.sh
```

## Pipeline Integration

The job integrates with the broader CI pipeline:

1. **Dependency**: Runs after dependency caching is warm
2. **Parallelism**: Can run in parallel with other test jobs
3. **Efficiency**: Only runs when relevant files change
4. **Stability**: No port-binding or flaky external dependencies

## Monitoring

When the job runs in CI:

1. Check GitLab pipeline for job status
2. Review artifacts for detailed failure information
3. Job logs show:
   - Which tests ran
   - Test counts and failures
   - Overall pass/fail status

## Troubleshooting

If the job fails:

1. **Check Test Output**: Review the specific failing test
2. **Route Conflicts**: Look for route definition conflicts
3. **Dependency Issues**: Check for unwanted cross-dependencies
4. **Configuration**: Verify config files are correct

## Performance

- **Typical Duration**: 5-10 seconds
- **Cache Hit**: Uses existing dependency cache
- **No External Services**: Pure unit tests, no database or services needed
- **Deterministic**: No random failures or timing issues

## Maintenance

To modify the CI job:

1. Edit `.gitlab-ci/test.yml`
2. Test locally with `./scripts/hawkeye/test-ci-isolation.sh`
3. Commit and push to trigger pipeline
4. Monitor job execution in GitLab

## Related Files

- **CI Config**: `.gitlab-ci/test.yml`
- **Mix Task**: `apps/prismatic/lib/mix/tasks/hawkeye.isolation.verify.ex`
- **Test Script**: `scripts/hawkeye/test-ci-isolation.sh`
- **Router Tests**: `apps/prismatic_hawkeye_web/test/prismatic_hawkeye_web/router_invariants_test.exs`
- **Compatibility Tests**: `apps/prismatic_web/test/prismatic_web/hawkeye/router_invariants_test.exs`
- **Coupling Tests**: `apps/prismatic_hawkeye_web/test/prismatic_hawkeye_web/coupling_guard_test.exs`

## Success Criteria

The CI job is successful when:

- ✅ All 15 tests pass (6 + 8 + 1)
- ✅ No coupling violations detected
- ✅ Route isolation maintained
- ✅ Legacy compatibility preserved
- ✅ Job completes in under 30 seconds

---

*Last Updated: 2025-12-28*
*Phase 1: CI Wiring Complete*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
