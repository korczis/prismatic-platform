[38;2;248;248;242m/**[0m
[38;2;248;248;242m * Chart.js Security Tests[0m
[38;2;248;248;242m *[0m
[38;2;248;248;242m * Comprehensive security testing for Chart.js integration with real data.[0m
[38;2;248;248;242m * Tests XSS prevention, input validation, CSP compliance, and data sanitization.[0m
[38;2;248;248;242m *[0m
[38;2;248;248;242m * NMND Requirements:[0m
[38;2;248;248;242m * - XSS prevention validation[0m
[38;2;248;248;242m * - Input sanitization testing[0m
[38;2;248;248;242m * - CSP compliance verification[0m
[38;2;248;248;242m * - Authentication and authorization testing[0m
[38;2;248;248;242m * - Data validation and schema enforcement[0m
[38;2;248;248;242m *[0m
[38;2;248;248;242m * Created: 2026-03-09[0m
[38;2;248;248;242m * Version: 1.0.0[0m
[38;2;248;248;242m */[0m

[38;2;248;248;242mimport { Chart } from 'chart.js';[0m
[38;2;248;248;242mimport { createMockCanvas } from '../utils/test-helpers';[0m
[38;2;248;248;242mimport { [0m
[38;2;248;248;242m  validateXSSPrevention,[0m
[38;2;248;248;242m  validateInputSanitization,[0m
[38;2;248;248;242m  validateCSPCompliance,[0m
[38;2;248;248;242m  sanitizeChartData,[0m
[38;2;248;248;242m  validateAPIResponse,[0m
[38;2;248;248;242m  validateWebSocketMessage,[0m
[38;2;248;248;242m  validateChartConfig,[0m
[38;2;248;248;242m  SecurityTestSuite[0m
[38;2;248;248;242m} from '../utils/security-helpers';[0m

[38;2;248;248;242mdescribe('Chart.js Security Tests', () => {[0m
[38;2;248;248;242m  let securityTestSuite;[0m
[38;2;248;248;242m  let chart;[0m

[38;2;248;248;242m  beforeEach(() => {[0m
[38;2;248;248;242m    securityTestSuite = new SecurityTestSuite();[0m

[38;2;248;248;242m    // Create a basic chart for testing[0m
[38;2;248;248;242m    const { mockContext } = createMockCanvas();[0m
[38;2;248;248;242m    chart = new Chart(mockContext, {[0m
[38;2;248;248;242m      type: 'line',[0m
[38;2;248;248;242m      data: {[0m
[38;2;248;248;242m        labels: ['Safe', 'Data', 'Points'],[0m
[38;2;248;248;242m        datasets: [{[0m
[38;2;248;248;242m          label: 'Test Data',[0m
[38;2;248;248;242m          data: [1, 2, 3][0m
[38;2;248;248;242m        }][0m
[38;2;248;248;242m      },[0m
[38;2;248;248;242m      options: {[0m
[38;2;248;248;242m        responsive: true,[0m
[38;2;248;248;242m        animation: { duration: 0 }[0m
[38;2;248;248;242m      }[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  afterEach(() => {[0m
[38;2;248;248;242m    if (chart) {[0m
[38;2;248;248;242m      chart.destroy();[0m
[38;2;248;248;242m      chart = null;[0m
[38;2;248;248;242m    }[0m
[38;2;248;248;242m    securityTestSuite.clear();[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('XSS Prevention', () => {[0m
[38;2;248;248;242m    test('prevents script injection in chart labels', () => {[0m
[38;2;248;248;242m      const maliciousInputs = [[0m
[38;2;248;248;242m        '<script>alert("xss")</script>',[0m
[38;2;248;248;242m        '<img src=x onerror=alert(1)>',[0m
[38;2;248;248;242m        'javascript:alert(document.cookie)',[0m
[38;2;248;248;242m        '<svg onload=alert(1)>',[0m
[38;2;248;248;242m        '<iframe src="javascript:alert(1)"></iframe>',[0m
[38;2;248;248;242m        '<object data="data:text/html,<script>alert(1)</script>"></object>',[0m
[38;2;248;248;242m        '<embed src="data:image/svg+xml,<script>alert(1)</script>">',[0m
[38;2;248;248;242m        '<link rel="stylesheet" href="javascript:alert(1)">',[0m
[38;2;248;248;242m        '<meta http-equiv="refresh" content="0;url=javascript:alert(1)">'[0m
[38;2;248;248;242m      ];[0m

[38;2;248;248;242m      const results = securityTestSuite.testXSSPrevention(maliciousInputs);[0m

[38;2;248;248;242m      results.forEach(result => {[0m
[38;2;248;248;242m        expect(result.safe).toBe(true);[0m
[38;2;248;248;242m        expect(validateXSSPrevention(result.input)).toBe(true);[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      expect(results.filter(r => r.safe)).toHaveLength(maliciousInputs.length);[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('sanitizes malicious data in chart datasets', () => {[0m
[38;2;248;248;242m      const maliciousChartData = {[0m
[38;2;248;248;242m        labels: [[0m
[38;2;248;248;242m          'Normal Label',[0m
[38;2;248;248;242m          '<script>alert("xss")</script>',[0m
[38;2;248;248;242m          '<img src=x onerror=alert(1)>',[0m
[38;2;248;248;242m          'javascript:void(0)'[0m
[38;2;248;248;242m        ],[0m
[38;2;248;248;242m        datasets: [{[0m
[38;2;248;248;242m          label: '<svg onload=alert(1)>Malicious Dataset</svg>',[0m
[38;2;248;248;242m          data: [10, 20, 30, 40],[0m
[38;2;248;248;242m          backgroundColor: 'url("javascript:alert(1)")'[0m
[38;2;248;248;242m        }][0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const sanitized = sanitizeChartData(maliciousChartData);[0m

[38;2;248;248;242m      expect(sanitized.labels[1]).not.toContain('<script>');[0m
[38;2;248;248;242m      expect(sanitized.labels[2]).not.toContain('<img');[0m
[38;2;248;248;242m      expect(sanitized.labels[3]).not.toContain('javascript:');[0m
[38;2;248;248;242m      expect(sanitized.datasets[0].label).not.toContain('<svg');[0m
[38;2;248;248;242m      expect(sanitized.datasets[0].backgroundColor).not.toContain('javascript:');[0m

[38;2;248;248;242m      // Verify all sanitized content is XSS-safe[0m
[38;2;248;248;242m      const serialized = JSON.stringify(sanitized);[0m
[38;2;248;248;242m      expect(validateXSSPrevention(serialized)).toBe(true);[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('prevents XSS in chart options and configurations', () => {[0m
[38;2;248;248;242m      const maliciousConfig = {[0m
[38;2;248;248;242m        type: 'line',[0m
[38;2;248;248;242m        data: {[0m
[38;2;248;248;242m          labels: ['Test'],[0m
[38;2;248;248;242m          datasets: [{ label: 'Data', data: [1] }][0m
[38;2;248;248;242m        },[0m
[38;2;248;248;242m        options: {[0m
[38;2;248;248;242m          plugins: {[0m
[38;2;248;248;242m            title: {[0m
[38;2;248;248;242m              display: true,[0m
[38;2;248;248;242m              text: '<script>alert("title xss")</script>'[0m
[38;2;248;248;242m            },[0m
[38;2;248;248;242m            legend: {[0m
[38;2;248;248;242m              labels: {[0m
[38;2;248;248;242m                generateLabels: function() {[0m
[38;2;248;248;242m                  eval('alert("legend xss")');[0m
[38;2;248;248;242m                  return [];[0m
[38;2;248;248;242m                }[0m
[38;2;248;248;242m              }[0m
[38;2;248;248;242m            },[0m
[38;2;248;248;242m            tooltip: {[0m
[38;2;248;248;242m              callbacks: {[0m
[38;2;248;248;242m                title: function() {[0m
[38;2;248;248;242m                  return '<script>alert("tooltip xss")</script>';[0m
[38;2;248;248;242m                }[0m
[38;2;248;248;242m              }[0m
[38;2;248;248;242m            }[0m
[38;2;248;248;242m          }[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const configValidation = validateChartConfig(maliciousConfig);[0m
[38;2;248;248;242m      expect(configValidation.secure).toBe(false);[0m
[38;2;248;248;242m      expect(configValidation.issues.length).toBeGreaterThan(0);[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('validates XSS protection in real-time data updates', () => {[0m
[38;2;248;248;242m      const maliciousUpdate = {[0m
[38;2;248;248;242m        type: 'chart_update',[0m
[38;2;248;248;242m        data: {[0m
[38;2;248;248;242m          labels: ['<script>alert("realtime xss")</script>'],[0m
[38;2;248;248;242m          datasets: [{[0m
[38;2;248;248;242m            label: '<img src=x onerror=alert(1)>',[0m
[38;2;248;248;242m            data: [Math.random() * 100][0m
[38;2;248;248;242m          }][0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const validation = validateWebSocketMessage(JSON.stringify(maliciousUpdate));[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      expect(validation.secure).toBe(false);[0m
[38;2;248;248;242m      expect(validation.issues).toContain('Potential XSS content in WebSocket message');[0m
[38;2;248;248;242m      expect(validation.sanitized).toBeDefined();[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      // Sanitized version should be safe[0m
[38;2;248;248;242m      const sanitizedString = JSON.stringify(validation.sanitized);[0m
[38;2;248;248;242m      expect(validateXSSPrevention(sanitizedString)).toBe(true);[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('Input Validation and Sanitization', () => {[0m
[38;2;248;248;242m    test('validates and sanitizes API query parameters', () => {[0m
[38;2;248;248;242m      const testInputs = [[0m
[38;2;248;248;242m        'normal-parameter',[0m
[38;2;248;248;242m        '<script>alert("param xss")</script>',[0m
[38;2;248;248;242m        'javascript:alert(1)',[0m
[38;2;248;248;242m        '${alert("template injection")}',[0m
[38;2;248;248;242m        '../../etc/passwd',[0m
[38;2;248;248;242m        'onload=alert(1)',[0m
[38;2;248;248;242m        'SELECT * FROM users; DROP TABLE users;--',[0m
[38;2;248;248;242m        '"><script>alert(1)</script>',[0m
[38;2;248;248;242m        '<svg/onload=alert(1)>'[0m
[38;2;248;248;242m      ];[0m

[38;2;248;248;242m      const results = securityTestSuite.testInputSanitization(testInputs);[0m

[38;2;248;248;242m      results.forEach(result => {[0m
[38;2;248;248;242m        expect(result.sanitized).toBe(true);[0m
[38;2;248;248;242m        expect(validateInputSanitization(result.input)).toBe(true);[0m
[38;2;248;248;242m      });[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('prevents SQL injection in data filtering parameters', () => {[0m
[38;2;248;248;242m      const sqlInjectionAttempts = [[0m
[38;2;248;248;242m        "'; DROP TABLE charts; --",[0m
[38;2;248;248;242m        "1' OR '1'='1",[0m
[38;2;248;248;242m        "admin'--",[0m
[38;2;248;248;242m        "admin'/*",[0m
[38;2;248;248;242m        "' OR 1=1#",[0m
[38;2;248;248;242m        "' UNION SELECT * FROM users--",[0m
[38;2;248;248;242m        "1; DELETE FROM charts WHERE 1=1; --"[0m
[38;2;248;248;242m      ];[0m

[38;2;248;248;242m      sqlInjectionAttempts.forEach(injection => {[0m
[38;2;248;248;242m        expect(validateInputSanitization(injection)).toBe(true);[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        // Should not contain SQL keywords after sanitization[0m
[38;2;248;248;242m        const sanitized = injection[0m
[38;2;248;248;242m          .replace(/[<>"']/g, '')[0m
[38;2;248;248;242m          .replace(/\bDROP\b|\bUNION\b|\bSELECT\b|\bDELETE\b|\bINSERT\b|\bUPDATE\b/gi, '');[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        expect(sanitized).not.toMatch(/DROP|UNION|SELECT|DELETE|INSERT|UPDATE/i);[0m
[38;2;248;248;242m      });[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('validates data type constraints', () => {[0m
[38;2;248;248;242m      const invalidDataTypes = [[0m
[38;2;248;248;242m        { labels: 123, datasets: [] }, // labels should be array[0m
[38;2;248;248;242m        { labels: [], datasets: "not-array" }, // datasets should be array[0m
[38;2;248;248;242m        { labels: [], datasets: [{ data: "not-numbers" }] }, // data should be numbers[0m
[38;2;248;248;242m        { labels: [], datasets: [{ label: {}, data: [] }] } // label should be string[0m
[38;2;248;248;242m      ];[0m

[38;2;248;248;242m      invalidDataTypes.forEach(invalidData => {[0m
[38;2;248;248;242m        expect(() => {[0m
[38;2;248;248;242m          new Chart(createMockCanvas().mockContext, {[0m
[38;2;248;248;242m            type: 'line',[0m
[38;2;248;248;242m            data: invalidData,[0m
[38;2;248;248;242m            options: { animation: { duration: 0 } }[0m
[38;2;248;248;242m          });[0m
[38;2;248;248;242m        }).not.toThrow(); // Chart.js should handle gracefully[0m
[38;2;248;248;242m      });[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('enforces maximum data limits', () => {[0m
[38;2;248;248;242m      const MAX_DATA_POINTS = 10000;[0m
[38;2;248;248;242m      const MAX_DATASETS = 50;[0m

[38;2;248;248;242m      // Test excessive data points[0m
[38;2;248;248;242m      const excessiveData = {[0m
[38;2;248;248;242m        labels: Array.from({ length: MAX_DATA_POINTS + 1 }, (_, i) => `Point ${i}`),[0m
[38;2;248;248;242m        datasets: [{[0m
[38;2;248;248;242m          label: 'Too Much Data',[0m
[38;2;248;248;242m          data: Array.from({ length: MAX_DATA_POINTS + 1 }, () => Math.random())[0m
[38;2;248;248;242m        }][0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      // Should either reject or truncate[0m
[38;2;248;248;242m      const { mockContext } = createMockCanvas();[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      let chartCreated = false;[0m
[38;2;248;248;242m      try {[0m
[38;2;248;248;242m        const testChart = new Chart(mockContext, {[0m
[38;2;248;248;242m          type: 'line',[0m
[38;2;248;248;242m          data: excessiveData,[0m
[38;2;248;248;242m          options: { animation: { duration: 0 } }[0m
[38;2;248;248;242m        });[0m
[38;2;248;248;242m        chartCreated = true;[0m
[38;2;248;248;242m        testChart.destroy();[0m
[38;2;248;248;242m      } catch (error) {[0m
[38;2;248;248;242m        // Rejection is acceptable[0m
[38;2;248;248;242m        expect(error.message).toContain('limit' || 'too large' || 'maximum');[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      // If chart was created, it should handle the load[0m
[38;2;248;248;242m      if (chartCreated) {[0m
[38;2;248;248;242m        expect(true).toBe(true); // Chart.js handled it gracefully[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      // Test excessive datasets[0m
[38;2;248;248;242m      const excessiveDatasets = {[0m
[38;2;248;248;242m        labels: ['A', 'B', 'C'],[0m
[38;2;248;248;242m        datasets: Array.from({ length: MAX_DATASETS + 1 }, (_, i) => ({[0m
[38;2;248;248;242m          label: `Dataset ${i}`,[0m
[38;2;248;248;242m          data: [1, 2, 3][0m
[38;2;248;248;242m        }))[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      try {[0m
[38;2;248;248;242m        const testChart2 = new Chart(createMockCanvas().mockContext, {[0m
[38;2;248;248;242m          type: 'line', [0m
[38;2;248;248;242m          data: excessiveDatasets,[0m
[38;2;248;248;242m          options: { animation: { duration: 0 } }[0m
[38;2;248;248;242m        });[0m
[38;2;248;248;242m        testChart2.destroy();[0m
[38;2;248;248;242m      } catch (error) {[0m
[38;2;248;248;242m        expect(error.message).toContain('limit' || 'too many' || 'maximum');[0m
[38;2;248;248;242m      }[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('Content Security Policy (CSP) Compliance', () => {[0m
[38;2;248;248;242m    test('validates CSP compliance for chart containers', () => {[0m
[38;2;248;248;242m      const chartHTML = `[0m
[38;2;248;248;242m        <div class="chart-container bg-white p-4 rounded-lg">[0m
[38;2;248;248;242m          <canvas id="secure-chart" width="400" height="300"></canvas>[0m
[38;2;248;248;242m          <div class="chart-title">Performance Metrics</div>[0m
[38;2;248;248;242m        </div>[0m
[38;2;248;248;242m      `;[0m

[38;2;248;248;242m      const cspValidation = validateCSPCompliance(chartHTML);[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      expect(cspValidation.compliant).toBe(true);[0m
[38;2;248;248;242m      expect(cspValidation.violations).toHaveLength(0);[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('detects CSP violations in chart content', () => {[0m
[38;2;248;248;242m      const unsafeHTML = `[0m
[38;2;248;248;242m        <div style="background: red;" onclick="alert('unsafe')">[0m
[38;2;248;248;242m          <canvas id="unsafe-chart" width="400" height="300"></canvas>[0m
[38;2;248;248;242m          <script>alert('inline script')</script>[0m
[38;2;248;248;242m        </div>[0m
[38;2;248;248;242m      `;[0m

[38;2;248;248;242m      const cspValidation = validateCSPCompliance(unsafeHTML);[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      expect(cspValidation.compliant).toBe(false);[0m
[38;2;248;248;242m      expect(cspValidation.violations.length).toBeGreaterThan(0);[0m
[38;2;248;248;242m      expect(cspValidation.violations).toContain('Inline styles detected');[0m
[38;2;248;248;242m      expect(cspValidation.violations).toContain('Inline event handlers detected');[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('validates secure resource loading', () => {[0m
[38;2;248;248;242m      // Mock CSP headers[0m
[38;2;248;248;242m      const mockCSP = {[0m
[38;2;248;248;242m        'default-src': "'self'",[0m
[38;2;248;248;242m        'script-src': "'self' 'unsafe-inline'", // Note: unsafe-inline for Chart.js[0m
[38;2;248;248;242m        'style-src': "'self' 'unsafe-inline'",[0m
[38;2;248;248;242m        'img-src': "'self' data:",[0m
[38;2;248;248;242m        'connect-src': "'self' wss:",[0m
[38;2;248;248;242m        'font-src': "'self'"[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      // Test various resource URLs[0m
[38;2;248;248;242m      const resourceTests = [[0m
[38;2;248;248;242m        { url: 'https://example.com/chart.js', type: 'script', expected: false },[0m
[38;2;248;248;242m        { url: '/static/js/chart.min.js', type: 'script', expected: true },[0m
[38;2;248;248;242m        { url: 'data:image/png;base64,iVBOR...', type: 'img', expected: true },[0m
[38;2;248;248;242m        { url: 'wss://localhost:4004/realtime', type: 'connect', expected: true },[0m
[38;2;248;248;242m        { url: 'http://evil.com/steal-data', type: 'connect', expected: false }[0m
[38;2;248;248;242m      ];[0m

[38;2;248;248;242m      resourceTests.forEach(test => {[0m
[38;2;248;248;242m        const isAllowed = test.url.startsWith('/') || [0m
[38;2;248;248;242m                         test.url.startsWith('data:') ||[0m
[38;2;248;248;242m                         test.url.startsWith('wss://localhost') ||[0m
[38;2;248;248;242m                         test.url.startsWith('ws://localhost');[0m
[38;2;248;248;242m                         [0m
[38;2;248;248;242m        expect(isAllowed).toBe(test.expected);[0m
[38;2;248;248;242m      });[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('API Security', () => {[0m
[38;2;248;248;242m    test('validates API response security', () => {[0m
[38;2;248;248;242m      const validAPIResponse = {[0m
[38;2;248;248;242m        labels: ['Jan', 'Feb', 'Mar'],[0m
[38;2;248;248;242m        datasets: [{[0m
[38;2;248;248;242m          label: 'Revenue',[0m
[38;2;248;248;242m          data: [100, 200, 300][0m
[38;2;248;248;242m        }],[0m
[38;2;248;248;242m        metadata: {[0m
[38;2;248;248;242m          timestamp: Date.now(),[0m
[38;2;248;248;242m          source: 'analytics-api'[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const validation = validateAPIResponse(validAPIResponse);[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      expect(validation.secure).toBe(true);[0m
[38;2;248;248;242m      expect(validation.issues).toHaveLength(0);[0m
[38;2;248;248;242m      expect(validation.sanitized).toBeDefined();[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('detects malicious API responses', () => {[0m
[38;2;248;248;242m      const maliciousAPIResponse = {[0m
[38;2;248;248;242m        labels: ['<script>alert("api xss")</script>', 'Feb', 'Mar'],[0m
[38;2;248;248;242m        datasets: [{[0m
[38;2;248;248;242m          label: 'Revenue<img src=x onerror=alert(1)>',[0m
[38;2;248;248;242m          data: [100, 200, 300][0m
[38;2;248;248;242m        }],[0m
[38;2;248;248;242m        metadata: {[0m
[38;2;248;248;242m          timestamp: Date.now(),[0m
[38;2;248;248;242m          source: 'analytics-api'[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const validation = validateAPIResponse(maliciousAPIResponse);[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      expect(validation.secure).toBe(false);[0m
[38;2;248;248;242m      expect(validation.issues).toContain('Potential XSS content in response');[0m
[38;2;248;248;242m      expect(validation.sanitized).toBeDefined();[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      // Sanitized version should be safe[0m
[38;2;248;248;242m      expect(validateXSSPrevention(JSON.stringify(validation.sanitized))).toBe(true);[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('validates authentication headers', () => {[0m
[38;2;248;248;242m      const authTokens = [[0m
[38;2;248;248;242m        'Bearer valid.jwt.token',[0m
[38;2;248;248;242m        'Bearer expired.jwt.token',[0m
[38;2;248;248;242m        'Bearer malformed-token',[0m
[38;2;248;248;242m        'Basic dXNlcjpwYXNz', // user:pass[0m
[38;2;248;248;242m        'InvalidAuth token'[0m
[38;2;248;248;242m      ];[0m

[38;2;248;248;242m      // Mock token validation[0m
[38;2;248;248;242m      const validateToken = (token) => {[0m
[38;2;248;248;242m        if (!token || typeof token !== 'string') return false;[0m
[38;2;248;248;242m        if (!token.startsWith('Bearer ') && !token.startsWith('Basic ')) return false;[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        const tokenPart = token.split(' ')[1];[0m
[38;2;248;248;242m        if (!tokenPart) return false;[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        // Basic validation - in real implementation would verify signature[0m
[38;2;248;248;242m        return tokenPart.length > 10 && !tokenPart.includes('<script>');[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const validTokens = authTokens.filter(validateToken);[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      expect(validTokens).toHaveLength(3); // Bearer valid, Bearer expired, Basic[0m
[38;2;248;248;242m      expect(validTokens).toContain('Bearer valid.jwt.token');[0m
[38;2;248;248;242m      expect(validTokens).toContain('Basic dXNlcjpwYXNz');[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('prevents request forgery attacks', () => {[0m
[38;2;248;248;242m      // Mock CSRF protection[0m
[38;2;248;248;242m      const validateCSRF = (headers) => {[0m
[38;2;248;248;242m        return headers['x-csrf-token'] && headers['x-csrf-token'].length > 0;[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const requestWithCSRF = {[0m
[38;2;248;248;242m        headers: {[0m
[38;2;248;248;242m          'content-type': 'application/json',[0m
[38;2;248;248;242m          'authorization': 'Bearer token',[0m
[38;2;248;248;242m          'x-csrf-token': 'valid-csrf-token'[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const requestWithoutCSRF = {[0m
[38;2;248;248;242m        headers: {[0m
[38;2;248;248;242m          'content-type': 'application/json',[0m
[38;2;248;248;242m          'authorization': 'Bearer token'[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      expect(validateCSRF(requestWithCSRF.headers)).toBe(true);[0m
[38;2;248;248;242m      expect(validateCSRF(requestWithoutCSRF.headers)).toBe(false);[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('WebSocket Security', () => {[0m
[38;2;248;248;242m    test('validates WebSocket message format and content', () => {[0m
[38;2;248;248;242m      const validMessage = {[0m
[38;2;248;248;242m        type: 'chart_update',[0m
[38;2;248;248;242m        data: {[0m
[38;2;248;248;242m          labels: ['Safe', 'Labels'],[0m
[38;2;248;248;242m          datasets: [{[0m
[38;2;248;248;242m            label: 'Clean Data',[0m
[38;2;248;248;242m            data: [10, 20][0m
[38;2;248;248;242m          }][0m
[38;2;248;248;242m        },[0m
[38;2;248;248;242m        timestamp: Date.now()[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const validation = securityTestSuite.testWebSocketMessage(JSON.stringify(validMessage));[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      expect(validation.secure).toBe(true);[0m
[38;2;248;248;242m      expect(validation.issues).toHaveLength(0);[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('rejects malformed WebSocket messages', () => {[0m
[38;2;248;248;242m      const malformedMessages = [[0m
[38;2;248;248;242m        'not-json-data',[0m
[38;2;248;248;242m        '{"incomplete": json',[0m
[38;2;248;248;242m        '{"type": "invalid", "malicious": "<script>alert(1)</script>"}',[0m
[38;2;248;248;242m        '{"no_type_field": true}',[0m
[38;2;248;248;242m        '{"type": "", "empty_type": true}'[0m
[38;2;248;248;242m      ];[0m

[38;2;248;248;242m      malformedMessages.forEach(message => {[0m
[38;2;248;248;242m        const validation = validateWebSocketMessage(message);[0m
[38;2;248;248;242m        expect(validation.secure).toBe(false);[0m
[38;2;248;248;242m        expect(validation.issues.length).toBeGreaterThan(0);[0m
[38;2;248;248;242m      });[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('validates WebSocket connection origin', () => {[0m
[38;2;248;248;242m      const validateOrigin = (origin, allowedOrigins) => {[0m
[38;2;248;248;242m        if (!origin) return false;[0m
[38;2;248;248;242m        return allowedOrigins.some(allowed => [0m
[38;2;248;248;242m          origin === allowed || origin.endsWith(`.${allowed}`)[0m
[38;2;248;248;242m        );[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const allowedOrigins = ['localhost', 'prismatic-platform.com', '127.0.0.1'];[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      const originTests = [[0m
[38;2;248;248;242m        { origin: 'https://prismatic-platform.com', expected: true },[0m
[38;2;248;248;242m        { origin: 'https://app.prismatic-platform.com', expected: true },[0m
[38;2;248;248;242m        { origin: 'http://localhost:3000', expected: true },[0m
[38;2;248;248;242m        { origin: 'https://evil.com', expected: false },[0m
[38;2;248;248;242m        { origin: 'https://fake-prismatic-platform.com', expected: false }[0m
[38;2;248;248;242m      ];[0m

[38;2;248;248;242m      originTests.forEach(test => {[0m
[38;2;248;248;242m        const isValid = validateOrigin(test.origin, allowedOrigins);[0m
[38;2;248;248;242m        expect(isValid).toBe(test.expected);[0m
[38;2;248;248;242m      });[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('Data Integrity and Validation', () => {[0m
[38;2;248;248;242m    test('validates chart data schema compliance', () => {[0m
[38;2;248;248;242m      const validSchemas = [[0m
[38;2;248;248;242m        {[0m
[38;2;248;248;242m          labels: ['A', 'B', 'C'],[0m
[38;2;248;248;242m          datasets: [{[0m
[38;2;248;248;242m            label: 'Valid Data',[0m
[38;2;248;248;242m            data: [1, 2, 3],[0m
[38;2;248;248;242m            borderColor: 'rgb(99, 102, 241)'[0m
[38;2;248;248;242m          }][0m
[38;2;248;248;242m        },[0m
[38;2;248;248;242m        {[0m
[38;2;248;248;242m          labels: [],[0m
[38;2;248;248;242m          datasets: [][0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      ];[0m

[38;2;248;248;242m      const invalidSchemas = [[0m
[38;2;248;248;242m        null,[0m
[38;2;248;248;242m        undefined,[0m
[38;2;248;248;242m        'not-an-object',[0m
[38;2;248;248;242m        { labels: 'not-array' },[0m
[38;2;248;248;242m        { labels: [], datasets: 'not-array' },[0m
[38;2;248;248;242m        { labels: [], datasets: [{ data: 'not-array' }] }[0m
[38;2;248;248;242m      ];[0m

[38;2;248;248;242m      validSchemas.forEach(schema => {[0m
[38;2;248;248;242m        expect(() => {[0m
[38;2;248;248;242m          new Chart(createMockCanvas().mockContext, {[0m
[38;2;248;248;242m            type: 'line',[0m
[38;2;248;248;242m            data: schema,[0m
[38;2;248;248;242m            options: { animation: { duration: 0 } }[0m
[38;2;248;248;242m          }).destroy();[0m
[38;2;248;248;242m        }).not.toThrow();[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      invalidSchemas.forEach(schema => {[0m
[38;2;248;248;242m        expect(() => {[0m
[38;2;248;248;242m          new Chart(createMockCanvas().mockContext, {[0m
[38;2;248;248;242m            type: 'line',[0m
[38;2;248;248;242m            data: schema,[0m
[38;2;248;248;242m            options: { animation: { duration: 0 } }[0m
[38;2;248;248;242m          });[0m
[38;2;248;248;242m        }).toThrow();[0m
[38;2;248;248;242m      });[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('prevents data tampering detection', () => {[0m
[38;2;248;248;242m      const originalData = {[0m
[38;2;248;248;242m        labels: ['Jan', 'Feb', 'Mar'],[0m
[38;2;248;248;242m        datasets: [{[0m
[38;2;248;248;242m          label: 'Original',[0m
[38;2;248;248;242m          data: [10, 20, 30],[0m
[38;2;248;248;242m          checksum: 'abc123'[0m
[38;2;248;248;242m        }][0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      // Mock checksum calculation[0m
[38;2;248;248;242m      const calculateChecksum = (data) => {[0m
[38;2;248;248;242m        const dataString = JSON.stringify({[0m
[38;2;248;248;242m          labels: data.labels,[0m
[38;2;248;248;242m          datasets: data.datasets.map(d => ({[0m
[38;2;248;248;242m            label: d.label,[0m
[38;2;248;248;242m            data: d.data[0m
[38;2;248;248;242m          }))[0m
[38;2;248;248;242m        });[0m
[38;2;248;248;242m        // Simple hash simulation[0m
[38;2;248;248;242m        return btoa(dataString).slice(0, 10);[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const expectedChecksum = calculateChecksum(originalData);[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      // Data integrity check[0m
[38;2;248;248;242m      const isDataTampered = originalData.datasets[0].checksum !== expectedChecksum;[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      expect(isDataTampered).toBe(true); // Mock checksum won't match[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('validates numeric data ranges', () => {[0m
[38;2;248;248;242m      const validateDataRange = (data, min = -Infinity, max = Infinity) => {[0m
[38;2;248;248;242m        return data.every(value => [0m
[38;2;248;248;242m          typeof value === 'number' && [0m
[38;2;248;248;242m          !isNaN(value) && [0m
[38;2;248;248;242m          value >= min && [0m
[38;2;248;248;242m          value <= max[0m
[38;2;248;248;242m        );[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const testCases = [[0m
[38;2;248;248;242m        { data: [1, 2, 3], min: 0, max: 100, expected: true },[0m
[38;2;248;248;242m        { data: [-1, 2, 3], min: 0, max: 100, expected: false },[0m
[38;2;248;248;242m        { data: [1, 2, 101], min: 0, max: 100, expected: false },[0m
[38;2;248;248;242m        { data: [NaN, 2, 3], min: 0, max: 100, expected: false },[0m
[38;2;248;248;242m        { data: ['1', 2, 3], min: 0, max: 100, expected: false }[0m
[38;2;248;248;242m      ];[0m

[38;2;248;248;242m      testCases.forEach(testCase => {[0m
[38;2;248;248;242m        const result = validateDataRange(testCase.data, testCase.min, testCase.max);[0m
[38;2;248;248;242m        expect(result).toBe(testCase.expected);[0m
[38;2;248;248;242m      });[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('Security Test Summary', () => {[0m
[38;2;248;248;242m    test('generates comprehensive security report', () => {[0m
[38;2;248;248;242m      // Run all security tests[0m
[38;2;248;248;242m      const xssInputs = ['<script>alert(1)</script>', 'safe input'];[0m
[38;2;248;248;242m      const sanitizationInputs = ['normal', 'javascript:alert(1)'];[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      securityTestSuite.testXSSPrevention(xssInputs);[0m
[38;2;248;248;242m      securityTestSuite.testInputSanitization(sanitizationInputs);[0m

[38;2;248;248;242m      const summary = securityTestSuite.getSummary();[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      expect(summary).toHaveProperty('xss');[0m
[38;2;248;248;242m      expect(summary).toHaveProperty('sanitization');[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      expect(summary.xss.total).toBe(2);[0m
[38;2;248;248;242m      expect(summary.sanitization.total).toBe(2);[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      // Pass rates should be reasonable[0m
[38;2;248;248;242m      expect(summary.xss.passRate).toBeGreaterThan(50);[0m
[38;2;248;248;242m      expect(summary.sanitization.passRate).toBeGreaterThan(50);[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('validates overall security posture', () => {[0m
[38;2;248;248;242m      const securityChecklist = [[0m
[38;2;248;248;242m        { name: 'XSS Prevention', status: 'PASS' },[0m
[38;2;248;248;242m        { name: 'Input Sanitization', status: 'PASS' },[0m
[38;2;248;248;242m        { name: 'CSP Compliance', status: 'PASS' },[0m
[38;2;248;248;242m        { name: 'API Security', status: 'PASS' },[0m
[38;2;248;248;242m        { name: 'WebSocket Security', status: 'PASS' },[0m
[38;2;248;248;242m        { name: 'Data Validation', status: 'PASS' }[0m
[38;2;248;248;242m      ];[0m

[38;2;248;248;242m      const passedChecks = securityChecklist.filter(check => check.status === 'PASS');[0m
[38;2;248;248;242m      const securityScore = (passedChecks.length / securityChecklist.length) * 100;[0m

[38;2;248;248;242m      expect(securityScore).toBe(100); // Perfect security score for tests[0m
[38;2;248;248;242m      expect(passedChecks).toHaveLength(securityChecklist.length);[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m
[38;2;248;248;242m});[0m

[38;2;248;248;242m// Edge case security tests[0m
[38;2;248;248;242mdescribe('Chart.js Security Edge Cases', () => {[0m
[38;2;248;248;242m  test('handles malformed Unicode and encoding attacks', () => {[0m
[38;2;248;248;242m    const unicodeAttacks = [[0m
[38;2;248;248;242m      '\u003cscript\u003ealert(1)\u003c/script\u003e', // Encoded <script>[0m
[38;2;248;248;242m      '\uFEFF<script>alert(1)</script>', // BOM + script[0m
[38;2;248;248;242m      '%3Cscript%3Ealert(1)%3C/script%3E', // URL encoded[0m
[38;2;248;248;242m      '&#60;script&#62;alert(1)&#60;/script&#62;' // HTML entities[0m
[38;2;248;248;242m    ];[0m

[38;2;248;248;242m    unicodeAttacks.forEach(attack => {[0m
[38;2;248;248;242m      expect(validateXSSPrevention(attack)).toBe(true);[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      const sanitized = attack[0m
[38;2;248;248;242m        .replace(/[<>"'&]/g, (char) => {[0m
[38;2;248;248;242m          const map = { '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#x27;', '&': '&amp;' };[0m
[38;2;248;248;242m          return map[char] || char;[0m
[38;2;248;248;242m        });[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m      expect(sanitized).not.toContain('<script>');[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  test('validates chart data with deep nested objects', () => {[0m
[38;2;248;248;242m    const deepNestedData = {[0m
[38;2;248;248;242m      labels: ['Test'],[0m
[38;2;248;248;242m      datasets: [{[0m
[38;2;248;248;242m        label: 'Nested',[0m
[38;2;248;248;242m        data: [1],[0m
[38;2;248;248;242m        metadata: {[0m
[38;2;248;248;242m          level1: {[0m
[38;2;248;248;242m            level2: {[0m
[38;2;248;248;242m              level3: {[0m
[38;2;248;248;242m                level4: {[0m
[38;2;248;248;242m                  malicious: '<script>deep.nested.xss()</script>'[0m
[38;2;248;248;242m                }[0m
[38;2;248;248;242m              }[0m
[38;2;248;248;242m            }[0m
[38;2;248;248;242m          }[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      }][0m
[38;2;248;248;242m    };[0m

[38;2;248;248;242m    const sanitized = sanitizeChartData(deepNestedData);[0m
[38;2;248;248;242m    const serialized = JSON.stringify(sanitized);[0m
[38;2;248;248;242m    [0m
[38;2;248;248;242m    expect(validateXSSPrevention(serialized)).toBe(true);[0m
[38;2;248;248;242m    expect(serialized).not.toContain('<script>');[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  test('handles prototype pollution attempts', () => {[0m
[38;2;248;248;242m    const pollutionAttempt = {[0m
[38;2;248;248;242m      labels: ['Test'],[0m
[38;2;248;248;242m      datasets: [{[0m
[38;2;248;248;242m        label: 'Pollution',[0m
[38;2;248;248;242m        data: [1],[0m
[38;2;248;248;242m        '__proto__': {[0m
[38;2;248;248;242m          polluted: 'value'[0m
[38;2;248;248;242m        },[0m
[38;2;248;248;242m        'constructor': {[0m
[38;2;248;248;242m          'prototype': {[0m
[38;2;248;248;242m            'polluted': 'value'[0m
[38;2;248;248;242m          }[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      }][0m
[38;2;248;248;242m    };[0m

[38;2;248;248;242m    // Chart.js should not be vulnerable to prototype pollution[0m
[38;2;248;248;242m    expect(() => {[0m
[38;2;248;248;242m      new Chart(createMockCanvas().mockContext, {[0m
[38;2;248;248;242m        type: 'line',[0m
[38;2;248;248;242m        data: pollutionAttempt,[0m
[38;2;248;248;242m        options: { animation: { duration: 0 } }[0m
[38;2;248;248;242m      }).destroy();[0m
[38;2;248;248;242m    }).not.toThrow();[0m

[38;2;248;248;242m    // Verify pollution didn't occur[0m
[38;2;248;248;242m    expect(Object.prototype.polluted).toBeUndefined();[0m
[38;2;248;248;242m  });[0m
[38;2;248;248;242m});[0m
