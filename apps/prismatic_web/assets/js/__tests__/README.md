# Academy JavaScript Test Suite

Comprehensive test infrastructure for Academy JavaScript components with 100% code coverage requirements.

## Architecture

### Test Structure

```
js/__tests__/
├── setup.js                    # Test environment configuration
├── test-utils.js              # Shared testing utilities
├── academy_components.test.js  # Individual component tests
├── academy_dashboard.test.js   # Dashboard component tests
├── academy_integration.test.js # Integration and workflow tests
└── README.md                  # This documentation
```

### Coverage Target Files

- `js/academy_components.js` - Alpine.js Academy components
- `js/academy_dashboard.js` - Dashboard orchestration component

## Test Categories

### 1. Component Unit Tests (`academy_components.test.js`)

Tests for all Alpine.js Academy components:

**signalMatrix Component:**
- Signal data initialization and management
- Real-time confidence updates with boundary validation
- Color coding and CSS class generation
- Signal selection and event dispatching
- Interval management and cleanup

**confidenceTracker Component:**
- Confidence tracking with history management
- Chart.js integration simulation
- Color-coded progress indicators
- Store watching and event handling
- History length management

**interconnectionNav Component:**
- API integration for interconnection data
- Error handling and graceful degradation
- Navigation event dispatching
- Data filtering by type (topic/labs/glossary)
- Hover states and preview functionality

**graceWizard Component:**
- Multi-step workflow management
- Step validation and progression logic
- Data persistence across steps
- Export functionality with file downloads
- Completion tracking and reporting

**topicFilter Component:**
- Filter state management
- Event dispatching for filter changes
- Active filter detection
- Expandable UI state
- Filter clearing and reset

**academy Store:**
- Global state management
- Evidence updates with confidence calculation
- Current topic tracking
- Cross-component data sharing

### 2. Dashboard Tests (`academy_dashboard.test.js`)

**Dashboard Controller:**
- Initialization and state management
- API integration (interconnections and recommendations)
- Loading states and error handling
- Retry mechanisms for failed requests

**Interconnection Visualization:**
- Visual connection system between topics
- DOM manipulation for highlights and lines
- Event handling for hover interactions
- Responsive behavior and cleanup

**Performance:**
- Efficient handling of large datasets
- Memory management for visual elements
- Real-time update performance
- Browser automation scenarios

### 3. Integration Tests (`academy_integration.test.js`)

**Component Communication:**
- Event-based communication between components
- Alpine.js store integration
- Data flow validation

**Real-time Data Flow:**
- Signal updates propagating to confidence tracker
- Store updates reaching all watchers
- History management under load

**Performance Under Load:**
- Handling hundreds of interconnection elements
- High-frequency signal updates
- Large dataset processing

**Memory Leak Prevention:**
- DOM element cleanup verification
- Event listener removal
- Interval and timeout cleanup

**Error Recovery:**
- API failure resilience
- Malformed data handling
- DOM manipulation error recovery

**Browser Automation:**
- Complete user workflows
- Mobile responsive behavior
- Accessibility compliance

## Testing Utilities

### `setup.js` - Test Environment

**Mocking Framework:**
- Chart.js comprehensive mocking
- Alpine.js framework simulation
- DOM API mocking (localStorage, fetch, Canvas)
- Custom Alpine.js component creation utilities

**Test Helpers:**
- `createAlpineComponent()` - Instantiate components for testing
- Custom Jest matchers for Alpine.js events
- Performance measurement utilities
- Memory leak detection helpers

### `test-utils.js` - Shared Utilities

**DOM Testing:**
```javascript
// Create mock Academy elements
const card = createMockTopicCard('osint-fundamentals', {
  title: 'OSINT Fundamentals',
  description: 'Basic OSINT concepts'
});

// Simulate user interactions
userEvents.click(element);
userEvents.hover(element);
userEvents.changeInput(inputElement, 'new value');
```

**Data Generation:**
```javascript
// Generate test data
const signals = mockData.signals(5);
const interconnections = mockData.interconnections(10);
const graceData = mockData.graceStepData();
```

**Performance Testing:**
```javascript
// Measure execution time
const { result, duration } = await performance.measureAsync(() => {
  return component.expensiveOperation();
});

// Assert performance requirements
await performance.expectFastExecution(fn, 100); // Max 100ms
```

**Memory Testing:**
```javascript
// Create many elements for testing
const elements = memoryLeak.createManyElements(1000);

// Clean up properly
memoryLeak.cleanupElements(elements);
```

## Running Tests

### Development Commands

```bash
# Run all tests with coverage
npm test

# Watch mode for development
npm run test:watch

# Academy-specific tests only
npm run test:academy

# Academy tests in watch mode
npm run test:academy:watch

# Coverage report
npm run test:coverage
```

### Coverage Requirements

**100% coverage required for:**
- All functions and methods
- All branches and conditions
- All statements and lines

**Coverage enforcement:**
- Global thresholds: 100% across all metrics
- Per-file thresholds for academy files
- CI/CD integration blocks merges below 100%

### Performance Requirements

**Execution time limits:**
- Component initialization: < 10ms
- API interactions: < 100ms
- DOM manipulation: < 50ms
- Integration workflows: < 200ms

**Memory requirements:**
- No memory leaks in DOM cleanup
- Event listener cleanup verification
- Interval/timeout proper disposal

## Test Organization Principles

### 1. Comprehensive Coverage

Every function, branch, and statement must be tested:

```javascript
// ✅ Good: Tests all branches
test('getSignalColor handles all risk levels', () => {
  expect(component.getSignalColor('HIGH RISK')).toBe('bg-red-500/20 border-red-500 text-red-300');
  expect(component.getSignalColor('MEDIUM RISK')).toBe('bg-yellow-500/20 border-yellow-500 text-yellow-300');
  expect(component.getSignalColor('LOW RISK')).toBe('bg-green-500/20 border-green-500 text-green-300');
  expect(component.getSignalColor('UNKNOWN')).toBe('bg-gray-500/20 border-gray-500 text-gray-300');
});
```

### 2. Isolated Testing

Each test is independent and properly cleaned up:

```javascript
beforeEach(() => {
  // Fresh component instance
  ({ instance: component, element } = createAlpineComponent('componentName'));
});

afterEach(() => {
  // Cleanup intervals, elements, listeners
  cleanup();
});
```

### 3. Real-world Scenarios

Tests simulate actual usage patterns:

```javascript
test('complete GRACE workflow matches real usage', async () => {
  // Step 1: Gather signals
  wizard.stepData.gather.signals.push('WHOIS', 'Social Media');

  // Step 2: Assess reliability
  wizard.nextStep();
  wizard.stepData.reliability.assessments = { 'WHOIS': 'high', 'Social Media': 'medium' };

  // Continue through all steps...
  // Verify complete workflow
});
```

### 4. Error Conditions

Comprehensive error handling testing:

```javascript
test('handles API failures gracefully', async () => {
  global.fetch.mockRejectedValueOnce(new Error('Network error'));

  await component.loadData();

  expect(component.error).toBe('Network error');
  expect(component.loading).toBe(false);
});
```

### 5. Performance Validation

Performance requirements enforced through testing:

```javascript
test('processes large datasets efficiently', () => {
  const { duration } = performance.measureSync(() => {
    component.processLargeDataset(generateLargeDataset(10000));
  });

  expect(duration).toBeLessThan(100);
});
```

## Integration with CI/CD

### Pre-commit Hooks

Tests run automatically before commits:
```bash
# In .githooks/pre-commit
cd apps/prismatic_web/assets && npm run test:academy
```

### Build Pipeline Integration

```yaml
# CI/CD configuration
test_javascript:
  script:
    - cd apps/prismatic_web/assets
    - npm ci
    - npm run test:coverage
  coverage: '/Lines\s*:\s*(\d+\.?\d*)%/'
```

### Quality Gates

- ❌ **Block merge** if coverage < 100%
- ❌ **Block merge** if tests fail
- ❌ **Block merge** if performance tests fail
- ✅ **Allow merge** only with complete test suite passing

## Debugging Failed Tests

### Common Issues

1. **Alpine.js Component Not Found**
```javascript
// Ensure component is imported
require('../academy_components.js');

// Check component registration
const component = global.Alpine.data.mock.calls
  .find(call => call[0] === 'componentName');
```

2. **Async Operation Timing**
```javascript
// Use proper async handling
await waitForAsyncOperations();

// Or use fake timers
jest.useFakeTimers();
jest.advanceTimersByTime(2000);
```

3. **DOM Cleanup Issues**
```javascript
// Ensure proper cleanup
afterEach(() => {
  while (document.body.firstChild) {
    document.body.removeChild(document.body.firstChild);
  }
});
```

4. **Mock State Pollution**
```javascript
// Reset mocks between tests
beforeEach(() => {
  jest.clearAllMocks();
  global.fetchMock.clearMocks();
});
```

### Debug Commands

```bash
# Run single test file
npm test academy_components.test.js

# Debug specific test
npm test -- --testNamePattern="signalMatrix"

# Verbose output
npm test -- --verbose

# Watch specific file
npm test -- --watch academy_components.test.js
```

## Best Practices

### 1. Test Naming

```javascript
// ✅ Good: Descriptive test names
test('updateConfidence clamps values between 0 and 100', () => {});
test('loadInterconnections handles API errors gracefully', () => {});

// ❌ Bad: Vague names
test('update works', () => {});
test('error handling', () => {});
```

### 2. Setup and Teardown

```javascript
// ✅ Good: Proper lifecycle management
beforeEach(() => {
  ({ instance: component, element } = createAlpineComponent('componentName'));
  document.body.appendChild(element);
});

afterEach(() => {
  if (element.parentNode) {
    element.parentNode.removeChild(element);
  }
  // Clear timers, intervals, event listeners
});
```

### 3. Assertion Quality

```javascript
// ✅ Good: Specific assertions
expect(component.signals).toHaveLength(4);
expect(component.signals[0]).toMatchObject({
  name: 'WHOIS',
  confidence: 85
});

// ❌ Bad: Generic assertions
expect(component.signals).toBeTruthy();
```

### 4. Mock Realism

```javascript
// ✅ Good: Realistic mock data
global.fetchMock.mockResponse('/api/v1/academy/get_interconnections', {
  data: {
    total_count: 15,
    recommendations: [
      { type: 'topic', title: 'OSINT Fundamentals', slug: 'osint-fundamentals' }
    ]
  }
});

// ❌ Bad: Minimal mocks
global.fetch.mockResolvedValue({ json: () => ({}) });
```

## Continuous Improvement

### Coverage Analysis

```bash
# Generate detailed coverage report
npm run test:coverage

# View HTML report
open coverage/lcov-report/index.html
```

### Performance Monitoring

```bash
# Run performance-focused tests
npm test -- --testPathPattern=integration

# Profile test execution
npm test -- --detectOpenHandles --forceExit
```

### Test Quality Metrics

- Test execution time should be < 30 seconds total
- Individual test files should complete in < 10 seconds
- Memory usage should remain stable across test runs
- No test flakiness or random failures

---

**Built for the Academy with precision. Ready for comprehensive JavaScript testing.**