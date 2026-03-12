# Browser Compatibility Testing Workflow

**Version**: 1.0.0 (NMND ABSOLUTE COMPLIANCE)
**Created**: 2026-03-12
**Based on**: MetaMask SES lockdown D3.js compatibility analysis
**Authority**: Orchestration Supreme Commander
**Enforcement**: MANDATORY - NON-BYPASSABLE

---

## 🎯 **WORKFLOW OVERVIEW**

This workflow establishes comprehensive browser extension compatibility testing methodology. Based on successful identification and resolution of D3.js MetaMask SES lockdown conflicts.

---

## 🔧 **TESTING MATRIX PHASES**

### **Phase 1: Environment Preparation**

**Duration**: 15-20 minutes
**Objective**: Set up comprehensive browser testing environments

**Browser Installation Matrix**:
```bash
# Primary Testing Environments
Chrome Stable + Clean Profile
Chrome Stable + MetaMask
Chrome Stable + MetaMask + uBlock Origin
Chrome Stable + MetaMask + Privacy Badger

Firefox Stable + Clean Profile
Firefox Stable + uBlock Origin
Firefox Stable + DuckDuckGo Privacy Essentials
Firefox Stable + Privacy Badger

Safari Stable + Clean Profile
Safari Stable + Standard Privacy Extensions

Edge Stable + Clean Profile
Edge Stable + Enterprise Security Extensions
```

**Extension Configuration**:
```javascript
// MetaMask test configuration
const METAMASK_TEST_CONFIG = {
  seedPhrase: "test test test test test test test test test test test junk",
  network: "localhost:8545",
  sesLockdown: true, // Verify SES is active
  testWallet: "0x..." // Test wallet address
};

// Privacy extension configurations
const PRIVACY_EXTENSIONS = {
  ublock: { filters: ['default', 'privacy', 'malware'] },
  privacy_badger: { learning: false, strict: true },
  duckduckgo: { tracking_protection: true, smarter_encryption: true }
};
```

### **Phase 2: Library Compatibility Testing**

**Duration**: 20-30 minutes
**Objective**: Test JavaScript library compatibility across environments

**D3.js Compatibility Test** (Reference Implementation):
```javascript
/**
 * D3.js MetaMask SES lockdown compatibility test
 */
async function testD3Compatibility() {
  const results = {
    timestamp: new Date().toISOString(),
    environment: detectEnvironment(),
    tests: {}
  };

  // Test 1: Basic D3 import
  try {
    const d3 = await import('d3');
    results.tests.import = { success: true };
  } catch (error) {
    results.tests.import = { success: false, error: error.message };
    return results; // Early exit if import fails
  }

  // Test 2: Prototype modification (fails with MetaMask SES)
  try {
    const d3 = await import('d3');
    const testFormat = d3.format('.2f');
    results.tests.prototypeModification = {
      success: true,
      sesLockdown: false
    };
  } catch (error) {
    results.tests.prototypeModification = {
      success: false,
      sesLockdown: error.message.includes("Cannot set property") &&
                   error.message.includes("which has only a getter"),
      error: error.message
    };
  }

  // Test 3: Fallback mechanism
  try {
    const fallbackResult = await loadChartJsFallback();
    results.tests.fallback = {
      success: true,
      library: fallbackResult.library,
      loadTime: fallbackResult.loadTime
    };
  } catch (error) {
    results.tests.fallback = { success: false, error: error.message };
  }

  return results;
}

function detectEnvironment() {
  return {
    userAgent: navigator.userAgent,
    hasMetaMask: typeof window !== 'undefined' && window.ethereum?.isMetaMask,
    extensions: detectInstalledExtensions(),
    canvasSupport: !!document.createElement('canvas').getContext('2d'),
    webglSupport: !!document.createElement('canvas').getContext('webgl')
  };
}
```

**Chart.js Compatibility Test**:
```javascript
/**
 * Chart.js compatibility test (should work in all environments)
 */
async function testChartJsCompatibility() {
  const results = {
    timestamp: new Date().toISOString(),
    environment: detectEnvironment(),
    tests: {}
  };

  // Test 1: Chart.js import
  try {
    const Chart = await import('chart.js');
    results.tests.import = { success: true };
  } catch (error) {
    results.tests.import = { success: false, error: error.message };
    return results;
  }

  // Test 2: Canvas creation
  try {
    const canvas = document.createElement('canvas');
    const ctx = canvas.getContext('2d');
    results.tests.canvas = {
      success: !!ctx,
      context: ctx ? 'available' : 'unavailable'
    };
  } catch (error) {
    results.tests.canvas = { success: false, error: error.message };
  }

  // Test 3: Chart creation
  try {
    const canvas = document.createElement('canvas');
    const ctx = canvas.getContext('2d');
    const Chart = (await import('chart.js')).default;

    const chart = new Chart(ctx, {
      type: 'line',
      data: { labels: ['A', 'B'], datasets: [{ data: [1, 2] }] }
    });

    chart.destroy(); // Clean up
    results.tests.chartCreation = { success: true };
  } catch (error) {
    results.tests.chartCreation = { success: false, error: error.message };
  }

  return results;
}
```

### **Phase 3: Extension Conflict Detection**

**Duration**: 15-25 minutes
**Objective**: Systematically identify and document extension conflicts

**MetaMask SES Detection**:
```javascript
/**
 * MetaMask SES lockdown detection
 */
function detectMetaMaskSES() {
  const tests = {
    metamaskPresent: typeof window !== 'undefined' && window.ethereum?.isMetaMask,
    sesLockdown: false,
    prototypesFrozen: false
  };

  try {
    // Test if Object prototype is frozen (SES indicator)
    const testObj = {};
    Object.defineProperty(Object.prototype, '_testSES', {
      value: true,
      configurable: true
    });
    delete Object.prototype._testSES;
    tests.sesLockdown = false;
  } catch (error) {
    tests.sesLockdown = true;
    tests.prototypesFrozen = true;
  }

  return tests;
}
```

**Privacy Extension Detection**:
```javascript
/**
 * Privacy extension interference detection
 */
function detectPrivacyExtensions() {
  const tests = {
    scriptBlocking: false,
    resourceBlocking: false,
    trackingPrevention: false,
    detectedExtensions: []
  };

  // Test for script blocking
  try {
    const testScript = document.createElement('script');
    testScript.src = 'data:text/javascript,console.log("test")';
    document.head.appendChild(testScript);
    setTimeout(() => document.head.removeChild(testScript), 100);
  } catch (error) {
    tests.scriptBlocking = true;
  }

  // Test for resource blocking patterns
  const testImage = new Image();
  testImage.onerror = () => {
    tests.resourceBlocking = true;
  };
  testImage.src = '/test-resource-that-might-be-blocked.png';

  // Detect common extensions
  if (typeof window !== 'undefined') {
    if (window.chrome?.runtime) tests.detectedExtensions.push('chrome-extension');
    if (window.adblockplugin) tests.detectedExtensions.push('adblock');
    if (window.uBlock) tests.detectedExtensions.push('ublock');
  }

  return tests;
}
```

### **Phase 4: Performance Impact Assessment**

**Duration**: 10-15 minutes
**Objective**: Measure extension impact on library performance

**Performance Testing**:
```javascript
/**
 * Performance impact measurement
 */
async function measurePerformanceImpact() {
  const baselineTime = performance.now();

  const results = {
    timestamp: new Date().toISOString(),
    environment: detectEnvironment(),
    performance: {}
  };

  // Measure D3.js load time (if compatible)
  try {
    const d3StartTime = performance.now();
    const d3 = await import('d3');
    const d3LoadTime = performance.now() - d3StartTime;

    results.performance.d3Load = d3LoadTime;
  } catch (error) {
    results.performance.d3Load = null;
    results.performance.d3Error = error.message;
  }

  // Measure Chart.js load time (fallback)
  try {
    const chartStartTime = performance.now();
    const Chart = await import('chart.js');
    const chartLoadTime = performance.now() - chartStartTime;

    results.performance.chartJsLoad = chartLoadTime;
  } catch (error) {
    results.performance.chartJsLoad = null;
    results.performance.chartJsError = error.message;
  }

  // Measure fallback activation time
  try {
    const fallbackStartTime = performance.now();
    await loadVisualizationWithFallback();
    const fallbackTime = performance.now() - fallbackStartTime;

    results.performance.fallbackActivation = fallbackTime;
  } catch (error) {
    results.performance.fallbackActivation = null;
    results.performance.fallbackError = error.message;
  }

  results.performance.totalTestTime = performance.now() - baselineTime;
  return results;
}
```

### **Phase 5: User Experience Validation**

**Duration**: 15-20 minutes
**Objective**: Verify user experience continuity across all environments

**UX Testing Scenarios**:
```javascript
/**
 * User experience validation tests
 */
const UX_TEST_SCENARIOS = [
  {
    name: 'Visualization Load',
    description: 'User loads page with visualization component',
    steps: [
      'Navigate to page with charts',
      'Wait for visualization to load',
      'Verify chart displays correctly',
      'Check for error messages',
      'Measure load time'
    ],
    expectedOutcome: 'Chart displays within 2 seconds, no error messages'
  },
  {
    name: 'Extension Conflict Handling',
    description: 'MetaMask user encounters D3.js conflict',
    steps: [
      'Ensure MetaMask is installed and active',
      'Load page with D3.js visualization',
      'Verify fallback activates automatically',
      'Check that Chart.js alternative displays',
      'Verify no broken UI elements'
    ],
    expectedOutcome: 'Seamless fallback to Chart.js, user unaware of conflict'
  },
  {
    name: 'Performance Under Load',
    description: 'Multiple visualizations with extensions active',
    steps: [
      'Load page with multiple charts',
      'Measure rendering time',
      'Check memory usage',
      'Verify interactive features work',
      'Test responsiveness'
    ],
    expectedOutcome: 'Performance within acceptable bounds (< 2x baseline)'
  }
];

async function runUXValidation() {
  const results = [];

  for (const scenario of UX_TEST_SCENARIOS) {
    const testResult = {
      scenario: scenario.name,
      timestamp: new Date().toISOString(),
      environment: detectEnvironment(),
      result: null,
      metrics: {},
      issues: []
    };

    try {
      const startTime = performance.now();

      // Execute scenario-specific test logic
      const outcome = await executeUXScenario(scenario);

      testResult.result = 'passed';
      testResult.metrics.executionTime = performance.now() - startTime;
      testResult.outcome = outcome;

    } catch (error) {
      testResult.result = 'failed';
      testResult.issues.push({
        type: 'exception',
        message: error.message,
        stack: error.stack
      });
    }

    results.push(testResult);
  }

  return results;
}
```

---

## 📋 **TESTING AUTOMATION**

### **Automated Test Suite**

**CI/CD Integration**:
```bash
#!/bin/bash
# Browser compatibility CI pipeline

echo "Starting browser compatibility test suite..."

# Run extension compatibility tests
npm run test:metamask-compatibility
npm run test:privacy-extension-compatibility
npm run test:ad-blocker-compatibility

# Performance impact assessment
npm run test:performance-with-extensions

# User experience validation
npm run test:ux-scenarios

echo "Generating compatibility matrix..."
npm run test:generate-compatibility-matrix
```

### **AIAD Command Integration**

**Workflow Commands**:
```bash
# Run full compatibility test suite
mix aiad.browser_compat_test --environment all --report detailed

# Test specific extension combination
mix aiad.browser_compat_test --browser chrome --extensions metamask,ublock --library d3

# Generate compatibility matrix
mix aiad.generate_compat_matrix --format json --output compatibility-matrix.json

# Validate fallback mechanisms
mix aiad.test_fallbacks --primary d3 --fallback chartjs --scenarios all
```

---

## 🎖️ **SUCCESS CRITERIA**

### **Compatibility Coverage Targets**

**Mandatory Coverage Requirements**:
- Browser coverage: Chrome, Firefox, Safari, Edge (100%)
- Extension coverage: MetaMask, uBlock, Privacy Badger, DuckDuckGo (100%)
- Library compatibility: D3.js fallback success rate > 99.9%
- Performance degradation: < 2x baseline in all scenarios

### **Quality Metrics**

**Testing Quality Indicators**:
- Test execution time: < 60 minutes total
- False positive rate: < 1%
- Coverage completeness: 100% of target combinations
- Documentation accuracy: 100% of findings documented

---

## 🛡️ **ENFORCEMENT PROTOCOLS**

### **Pre-Release Requirements**

**Every release MUST pass**:
- [ ] Full browser compatibility matrix
- [ ] Extension conflict testing
- [ ] Performance impact assessment
- [ ] User experience validation
- [ ] Fallback mechanism verification
- [ ] Documentation updates

### **Production Monitoring**

**Continuous Compatibility Oversight**:
- Real-time extension conflict detection
- Performance impact monitoring
- User experience metric tracking
- Compatibility matrix updates

---

*Built for comprehensive browser compatibility assurance.*
**Authority**: Orchestration Supreme Commander | **Enforcement**: ABSOLUTE | **Version**: 1.0.0

---

**Related Workflows**:
- [Production Error Analysis](.aiad/workflows/production-error-analysis.workflow.md)
- [Graceful Degradation Implementation](.aiad/workflows/graceful-degradation.workflow.md)
- [JavaScript Library Integration](.aiad/workflows/js-library-integration.workflow.md)
- [Performance Testing](.aiad/workflows/performance-testing.workflow.md)