# Browser Extension Conflicts - Troubleshooting Guide

**Version**: 1.0.0 (Production Ready)
**Created**: 2026-03-12
**Based on**: D3.js MetaMask SES lockdown investigation
**Status**: Live Documentation

---

## 🚨 **COMMON EXTENSION CONFLICTS**

### **MetaMask + D3.js Visualization Issues**

**Symptoms**:
```
Error: Cannot set property 'format' of #<Object> which has only a getter
TypeError: d3.format is not a function
Visualization components fail to load or display incorrectly
```

**Root Cause**: MetaMask's SES (Secure EcmaScript) lockdown prevents D3.js from modifying Object prototypes

**Solution**: ✅ **EXPECTED BEHAVIOR - Not a Bug**

**Automatic Fallback**: Platform automatically detects SES lockdown and switches to Chart.js
```javascript
// This is working as designed
try {
  const d3 = await import('d3');
  const testFormat = d3.format('.2f'); // Fails with MetaMask SES
  // Use D3.js normally
} catch (error) {
  // Automatically switches to Chart.js fallback
  console.info('Using Chart.js fallback due to browser security settings');
}
```

**User Impact**: None - visualizations continue working with Chart.js alternative

---

## 🔧 **TROUBLESHOOTING STEPS**

### **Step 1: Identify Extension Conflict**

**Check Browser Extensions**:
1. Open browser developer tools (F12)
2. Look for extension-related errors in console
3. Check if MetaMask icon is visible in browser toolbar
4. Note any privacy/ad-blocking extensions

**Common Extension Indicators**:
- MetaMask: `window.ethereum.isMetaMask === true`
- uBlock Origin: Console warnings about blocked resources
- Privacy Badger: Scripts marked as tracking
- DuckDuckGo Privacy: Enhanced privacy warnings

### **Step 2: Verify Fallback Mechanism**

**Expected Behavior Verification**:
```javascript
// Check if fallback is working correctly
console.log('Current visualization library:', getCurrentVisualizationLibrary());
// Should show 'chartjs' when MetaMask SES is active
```

**Fallback Quality Check**:
- ✅ Visualizations display correctly
- ✅ Interactions work (zoom, hover, click)
- ✅ Data updates properly
- ✅ Performance is acceptable (< 2x baseline)

### **Step 3: Performance Validation**

**Acceptable Performance Metrics**:
```javascript
// Measure fallback performance
const startTime = performance.now();
await loadVisualization();
const loadTime = performance.now() - startTime;

// Acceptable thresholds:
// - Chart.js load: < 400ms
// - Rendering: < 1000ms
// - User interaction response: < 100ms
```

---

## 📋 **SPECIFIC EXTENSION SOLUTIONS**

### **MetaMask (SES Lockdown)**

**Issue**: Prevents D3.js prototype modification
**Status**: ✅ Resolved with automatic Chart.js fallback
**Action Required**: None

**Verification**:
```bash
# Check if fallback is working
curl -s localhost:4000/api/v1/health | jq '.visualization_status'
# Should return: { "primary": "d3", "active": "chartjs", "reason": "ses_lockdown" }
```

### **uBlock Origin**

**Issue**: May block third-party chart resources
**Status**: ✅ Compatible
**Solution**: Self-hosted libraries avoid blocking

**If Issues Occur**:
1. Check uBlock dashboard for blocked requests
2. Verify all chart libraries are self-hosted
3. Check whitelist for local development domains

### **Privacy Badger**

**Issue**: May block analytics or tracking scripts
**Status**: ✅ Compatible
**Solution**: Essential visualization scripts are not blocked

**Verification**:
1. Check Privacy Badger popup for blocked items
2. Verify visualization scripts are marked as essential
3. No action required for core functionality

### **DuckDuckGo Privacy Essentials**

**Issue**: Enhanced privacy may affect script execution
**Status**: ✅ Compatible
**Solution**: First-party scripts unaffected

**Verification**:
1. Check extension dashboard for interventions
2. Verify visualization loads without errors
3. Performance should remain normal

---

## 🔍 **DIAGNOSTIC COMMANDS**

### **Browser Console Diagnostics**

**Extension Detection**:
```javascript
// Detect installed extensions and their impact
window.prismaticDiagnostics = {
  metamask: typeof window.ethereum !== 'undefined' && window.ethereum.isMetaMask,
  sesLockdown: (() => {
    try {
      Object.defineProperty(Object.prototype, '_test', { value: 1, configurable: true });
      delete Object.prototype._test;
      return false;
    } catch (e) { return true; }
  })(),
  canvasSupport: !!document.createElement('canvas').getContext('2d'),
  webglSupport: !!document.createElement('canvas').getContext('webgl'),
  currentVisualizationLibrary: getCurrentVisualizationLibrary?.() || 'unknown'
};
console.table(window.prismaticDiagnostics);
```

**Performance Check**:
```javascript
// Measure current performance
performance.mark('viz-start');
// Trigger visualization load
performance.mark('viz-end');
performance.measure('viz-load', 'viz-start', 'viz-end');
console.log('Visualization load time:', performance.getEntriesByName('viz-load')[0].duration + 'ms');
```

### **Network Diagnostics**

**Check Resource Loading**:
```bash
# In browser dev tools Network tab, filter by:
XHR/Fetch  # API calls
JS         # JavaScript libraries
Other      # Chart resources

# Look for:
✅ Status 200 - Resources loading correctly
❌ Status blocked - Extension interference
⚠️  Status 4xx/5xx - Server issues
```

---

## 🛡️ **WHEN TO TAKE ACTION**

### **No Action Required** (Expected Behavior)

- MetaMask shows SES lockdown errors ✅
- Chart.js fallback activates automatically ✅
- Performance is within acceptable range (< 2x) ✅
- User functionality remains intact ✅

### **Investigation Required** (Unexpected Issues)

- Visualizations completely fail to load ❌
- No fallback mechanism activates ❌
- Performance degradation > 3x baseline ❌
- Error messages visible to users ❌
- Functionality loss without alternatives ❌

### **NMND Action Required** (Bugs)

- Unhandled JavaScript exceptions ❌
- Missing error boundaries causing crashes ❌
- Memory leaks or resource exhaustion ❌
- Silent failures without user feedback ❌
- Logic errors in calculation or display ❌

---

## 📈 **MONITORING & METRICS**

### **Production Monitoring**

**Key Metrics to Track**:
```javascript
// Automatic telemetry collection
const telemetry = {
  extensionConflicts: {
    metamask_ses_activations: count,
    ublock_resource_blocks: count,
    privacy_script_blocks: count
  },
  fallbackPerformance: {
    d3_to_chartjs_time: avgMs,
    chartjs_render_time: avgMs,
    user_satisfaction: score
  },
  errorRates: {
    total_visualization_errors: rate,
    extension_related_errors: rate,
    unexpected_errors: rate
  }
};
```

**Alert Thresholds**:
- Extension conflict rate > 5%: Information (expected)
- Fallback failure rate > 0.1%: Warning
- Visualization error rate > 1%: Critical
- Performance degradation > 3x: Critical

---

## 🔄 **CONTINUOUS IMPROVEMENT**

### **Monthly Extension Review**

**Process**:
1. Review new browser extension releases
2. Test compatibility with popular privacy tools
3. Update fallback mechanisms if needed
4. Enhance performance optimization
5. Update documentation with new patterns

### **User Feedback Integration**

**Feedback Channels**:
- Browser console information messages
- Optional user experience surveys
- Performance metric analysis
- Error rate monitoring

---

*Built for seamless browser extension compatibility.*
**Last Updated**: 2026-03-12 | **Status**: Production Ready | **Authority**: Platform Documentation

---

**Related Guides**:
- Error Analysis Guide (`error-analysis.md`, planned — not yet written)
- Performance Troubleshooting (`performance-issues.md`, planned — not yet written)
- JavaScript Library Issues (`javascript-library-conflicts.md`, planned — not yet written)
- Network Connectivity Issues (`network-troubleshooting.md`, planned — not yet written)