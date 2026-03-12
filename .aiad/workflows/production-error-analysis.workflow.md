# Production Error Analysis Workflow

**Version**: 1.0.0 (NMND ABSOLUTE COMPLIANCE)
**Created**: 2026-03-12
**Based on**: D3.js MetaMask SES lockdown compatibility analysis
**Authority**: Orchestration Supreme Commander
**Enforcement**: MANDATORY - NON-BYPASSABLE

---

## 🎯 **WORKFLOW OVERVIEW**

This workflow establishes systematic production error analysis methodology for screenshot-to-code correlation and root cause determination. Based on successful D3.js MetaMask compatibility investigation pattern.

---

## 🔧 **WORKFLOW PHASES**

### **Phase 1: Error Evidence Collection**

**Duration**: 5-10 minutes
**Objective**: Gather comprehensive error information

**Steps**:
1. **Screenshot Analysis**:
```bash
# Extract error details from provided screenshots
- Error message text (exact wording)
- Stack trace information (if visible)
- Browser console state
- Network tab status
- Application state at error time
- User interaction context
```

2. **Environment Context**:
```bash
# Identify user environment factors
- Browser type and version
- Browser extensions detected
- Network conditions
- Device capabilities
- Time and frequency of error
```

3. **Error Message Documentation**:
```markdown
## Error Evidence Report
- **Error Text**: [exact error message]
- **Error Location**: [file/component/function]
- **Trigger Condition**: [user action or system state]
- **Environment**: [browser, extensions, network]
- **Frequency**: [one-time, intermittent, consistent]
```

### **Phase 2: Code Correlation Analysis**

**Duration**: 10-15 minutes
**Objective**: Map error to specific code locations

**Steps**:
1. **Error Message Search**:
```bash
# Search codebase for exact error text
grep -r "exact error message text" .
rg "error pattern regex" --type js --type tsx
```

2. **Stack Trace Analysis**:
```bash
# If stack trace available, trace to source
- Identify originating function
- Analyze call chain
- Check error propagation path
- Verify error boundaries
```

3. **Library Investigation**:
```bash
# For library-related errors (like D3.js SES lockdown)
- Check dynamic imports
- Verify compatibility layers
- Analyze fallback mechanisms
- Test graceful degradation paths
```

### **Phase 3: Root Cause Classification**

**Duration**: 5-10 minutes
**Objective**: Determine Expected vs Unexpected error classification

**Expected Error Patterns**:
```javascript
// MetaMask SES lockdown (D3.js compatibility)
if (error.message.includes("Cannot set property") &&
    error.message.includes("which has only a getter")) {
  return "EXPECTED: MetaMask SES lockdown - graceful degradation required";
}

// Browser extension conflicts
if (error.message.includes("blocked by extension") ||
    error.message.includes("CSP violation")) {
  return "EXPECTED: Extension conflict - fallback mechanism needed";
}

// Network failures with fallbacks
if (error.name === "NetworkError" && hasFallbackMechanism) {
  return "EXPECTED: Network failure - fallback should activate";
}
```

**Unexpected Error Patterns**:
```javascript
// Unhandled exceptions
if (error.stack && !hasErrorBoundary) {
  return "UNEXPECTED: Missing error boundary - NMND violation";
}

// Resource leaks
if (error.message.includes("memory") || error.message.includes("leak")) {
  return "UNEXPECTED: Resource management issue - NMND violation";
}

// Logic errors
if (error.message.includes("undefined") && !hasValidation) {
  return "UNEXPECTED: Missing input validation - NMND violation";
}
```

### **Phase 4: Solution Implementation**

**Duration**: 15-30 minutes (Expected) | 30-60 minutes (Unexpected)
**Objective**: Implement appropriate resolution

**For Expected Errors**:
```bash
# Verify/Improve Graceful Degradation
1. Confirm fallback mechanism exists and works
2. Enhance user experience during fallback
3. Improve error messaging (if user-facing)
4. Document the compatibility pattern
5. Add monitoring for fallback activation
```

**For Unexpected Errors**:
```bash
# NMND Compliance Protocol
1. Create regression test reproducing the error
2. Implement permanent fix (no temporary workarounds)
3. Add comprehensive error boundaries
4. Enhance input validation/error handling
5. Verify fix doesn't introduce new issues
6. Update documentation with prevention pattern
```

### **Phase 5: Verification & Documentation**

**Duration**: 10-15 minutes
**Objective**: Ensure solution quality and completeness

**Verification Steps**:
```bash
# Test solution across environments
1. Reproduce original error condition
2. Verify fix/fallback works correctly
3. Test performance impact
4. Validate user experience
5. Check for regression introduction
```

**Documentation Requirements**:
```markdown
## Error Analysis Report
### Error Classification: [Expected/Unexpected]
### Root Cause: [detailed technical analysis]
### Solution Type: [Enhancement/Fix/Documentation]
### Implementation:
- Files modified: [list]
- Tests added: [list]
- Performance impact: [measurement]
### Verification:
- [✅/❌] Original error condition tested
- [✅/❌] Solution works correctly
- [✅/❌] No regressions introduced
- [✅/❌] Documentation updated
### NMND Compliance: [✅ Full compliance / ❌ Violations]
### NWB Compliance: [✅ Permanent solution / ❌ Temporary fix]
```

---

## 🛡️ **WORKFLOW AUTOMATION**

### **Automated Error Pattern Recognition**

**Error Classification Script**:
```javascript
/**
 * Automated error classification based on patterns
 */
class ErrorClassifier {
  static classify(error, context) {
    const patterns = {
      expected: [
        /Cannot set property.*which has only a getter/, // MetaMask SES
        /blocked.*extension/, // Browser extension conflicts
        /CSP.*violation/, // Content Security Policy
        /Network.*timeout.*fallback/ // Network with fallback
      ],
      unexpected: [
        /undefined.*not a function/, // Missing validation
        /Memory.*leak/, // Resource management
        /Unhandled.*rejection/, // Missing error handling
        /Maximum call stack/ // Logic errors
      ]
    };

    for (const pattern of patterns.expected) {
      if (pattern.test(error.message)) {
        return { type: 'expected', pattern: pattern.source };
      }
    }

    for (const pattern of patterns.unexpected) {
      if (pattern.test(error.message)) {
        return { type: 'unexpected', pattern: pattern.source };
      }
    }

    return { type: 'unknown', requiresManualAnalysis: true };
  }
}
```

### **Workflow Orchestration Commands**

**AIAD Command Integration**:
```bash
# Trigger error analysis workflow
mix aiad.error_analysis --screenshot path/to/screenshot.png --error "error message"

# D3.js MetaMask specific analysis
mix aiad.d3_metamask_analysis --component visualization --error "SES lockdown"

# Browser compatibility analysis
mix aiad.browser_compat --extension metamask --library d3 --fallback chartjs

# Generate error analysis report
mix aiad.error_report --classification expected --solution fallback --verification complete
```

---

## 📋 **SUCCESS METRICS**

### **Workflow Performance Targets**

**Time to Resolution**:
- Expected errors: < 30 minutes total
- Unexpected errors: < 60 minutes total
- Error classification: < 10 minutes
- Solution verification: < 15 minutes

**Quality Metrics**:
- Error classification accuracy: > 95%
- Solution effectiveness: > 99%
- Regression introduction rate: < 1%
- Documentation completeness: 100%

### **NMND Compliance Metrics**

**Mandatory Compliance Indicators**:
- All unexpected errors must have regression tests: 100%
- All fixes must be permanent (no temporary workarounds): 100%
- All error boundaries must be comprehensive: 100%
- All solutions must pass NWB validation: 100%

---

## 🔄 **CONTINUOUS IMPROVEMENT**

### **Pattern Recognition Enhancement**

**Learning from Each Analysis**:
```javascript
// Update error classification patterns based on new learnings
const LEARNED_PATTERNS = {
  'd3_metamask_ses': {
    pattern: /Cannot set property.*format.*getter/,
    classification: 'expected',
    solution: 'chartjs_fallback',
    verification: 'compatibility_test'
  },
  // Add new patterns as discovered
};
```

### **Workflow Evolution**

**Quarterly Reviews Required**:
- Error pattern accuracy assessment
- Workflow timing optimization
- Tool integration improvements
- Documentation quality enhancement
- Success metric evaluation

---

## 🎖️ **WORKFLOW CERTIFICATION**

### **Practitioner Requirements**

**All team members MUST**:
- Complete D3.js MetaMask case study review
- Practice error classification methodology
- Demonstrate expected vs unexpected distinction
- Pass NMND compliance verification
- Show NWB solution implementation capability

### **Workflow Validation**

**Annual Workflow Verification**:
- Process timing measurement
- Classification accuracy testing
- Solution quality assessment
- Documentation completeness review
- Continuous improvement implementation

---

*Built for systematic production error resolution.*
**Authority**: Orchestration Supreme Commander | **Enforcement**: ABSOLUTE | **Version**: 1.0.0

---

**Related Workflows**:
- [Browser Compatibility Testing](.aiad/workflows/browser-compatibility-testing.workflow.md)
- [Graceful Degradation Implementation](.aiad/workflows/graceful-degradation.workflow.md)
- [JavaScript Library Integration](.aiad/workflows/js-library-integration.workflow.md)
- [NMND Compliance Validation](.aiad/workflows/nmnd-compliance.workflow.md)