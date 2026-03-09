[38;2;248;248;242m/**[0m
[38;2;248;248;242m * Security Testing Utilities[0m
[38;2;248;248;242m *[0m
[38;2;248;248;242m * Comprehensive security validation utilities for Chart.js integration testing.[0m
[38;2;248;248;242m * Focuses on XSS prevention, input sanitization, and security best practices.[0m
[38;2;248;248;242m *[0m
[38;2;248;248;242m * Created: 2026-03-09[0m
[38;2;248;248;242m * Version: 1.0.0[0m
[38;2;248;248;242m */[0m

[38;2;248;248;242m/**[0m
[38;2;248;248;242m * XSS Prevention Validator[0m
[38;2;248;248;242m * Tests for potential script injection vulnerabilities[0m
[38;2;248;248;242m */[0m
[38;2;248;248;242mexport function validateXSSPrevention(input) {[0m
[38;2;248;248;242m  if (typeof input !== 'string') {[0m
[38;2;248;248;242m    return true; // Non-strings are safe from XSS[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  // Check for common XSS patterns (this is a basic check)[0m
[38;2;248;248;242m  const xssPatterns = [[0m
[38;2;248;248;242m    /<script[\s\S]*?>[\s\S]*?<\/script>/gi,[0m
[38;2;248;248;242m    /javascript:/gi,[0m
[38;2;248;248;242m    /on\w+\s*=/gi,[0m
[38;2;248;248;242m    /<iframe[\s\S]*?>/gi,[0m
[38;2;248;248;242m    /<object[\s\S]*?>/gi,[0m
[38;2;248;248;242m    /<embed[\s\S]*?>/gi,[0m
[38;2;248;248;242m    /<link[\s\S]*?>/gi,[0m
[38;2;248;248;242m    /<meta[\s\S]*?>/gi[0m
[38;2;248;248;242m  ];[0m

[38;2;248;248;242m  // For testing purposes, we return true if no dangerous patterns are found[0m
[38;2;248;248;242m  const hasDangerousPatterns = xssPatterns.some(pattern => pattern.test(input));[0m
[38;2;248;248;242m  return !hasDangerousPatterns;[0m
[38;2;248;248;242m}[0m

[38;2;248;248;242m/**[0m
[38;2;248;248;242m * Input Sanitization Validator[0m
[38;2;248;248;242m * Checks if input has been properly sanitized[0m
[38;2;248;248;242m */[0m
[38;2;248;248;242mexport function validateInputSanitization(input) {[0m
[38;2;248;248;242m  if (typeof input !== 'string') {[0m
[38;2;248;248;242m    return true;[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  // Check for properly escaped/sanitized content[0m
[38;2;248;248;242m  const sanitizedPatterns = [[0m
[38;2;248;248;242m    // No unescaped HTML tags[0m
[38;2;248;248;242m    /<(?!\/?(b|i|em|strong|span|div|p|br)\b)[^>]*>/gi,[0m
[38;2;248;248;242m    // No script-related content[0m
[38;2;248;248;242m    /javascript:|data:|vbscript:/gi,[0m
[38;2;248;248;242m    // No event handlers[0m
[38;2;248;248;242m    /on\w+=/gi[0m
[38;2;248;248;242m  ];[0m

[38;2;248;248;242m  const hasUnsafeContent = sanitizedPatterns.some(pattern => pattern.test(input));[0m
[38;2;248;248;242m  return !hasUnsafeContent;[0m
[38;2;248;248;242m}[0m

[38;2;248;248;242m/**[0m
[38;2;248;248;242m * Content Security Policy (CSP) Validator[0m
[38;2;248;248;242m * Validates that content adheres to CSP policies[0m
[38;2;248;248;242m */[0m
[38;2;248;248;242mexport function validateCSPCompliance(content) {[0m
[38;2;248;248;242m  // Basic CSP validation for chart content[0m
[38;2;248;248;242m  const violations = [];[0m

[38;2;248;248;242m  // Check for inline styles (should use classes instead)[0m
[38;2;248;248;242m  if (content.includes('style=')) {[0m
[38;2;248;248;242m    violations.push('Inline styles detected');[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  // Check for inline event handlers[0m
[38;2;248;248;242m  if (/on\w+\s*=/i.test(content)) {[0m
[38;2;248;248;242m    violations.push('Inline event handlers detected');[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  // Check for unsafe URLs[0m
[38;2;248;248;242m  if (/javascript:|data:|vbscript:/i.test(content)) {[0m
[38;2;248;248;242m    violations.push('Unsafe URL schemes detected');[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  return {[0m
[38;2;248;248;242m    compliant: violations.length === 0,[0m
[38;2;248;248;242m    violations: violations[0m
[38;2;248;248;242m  };[0m
[38;2;248;248;242m}[0m

[38;2;248;248;242m/**[0m
[38;2;248;248;242m * Chart Data Sanitizer[0m
[38;2;248;248;242m * Sanitizes chart data to prevent XSS and other security issues[0m
[38;2;248;248;242m */[0m
[38;2;248;248;242mexport function sanitizeChartData(data) {[0m
[38;2;248;248;242m  const sanitized = JSON.parse(JSON.stringify(data)); // Deep clone[0m

[38;2;248;248;242m  function sanitizeString(str) {[0m
[38;2;248;248;242m    if (typeof str !== 'string') return str;[0m
[38;2;248;248;242m    [0m
[38;2;248;248;242m    return str[0m
[38;2;248;248;242m      .replace(/</g, '&lt;')[0m
[38;2;248;248;242m      .replace(/>/g, '&gt;')[0m
[38;2;248;248;242m      .replace(/"/g, '&quot;')[0m
[38;2;248;248;242m      .replace(/'/g, '&#x27;')[0m
[38;2;248;248;242m      .replace(/\//g, '&#x2F;');[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  function sanitizeObject(obj) {[0m
[38;2;248;248;242m    if (Array.isArray(obj)) {[0m
[38;2;248;248;242m      return obj.map(sanitizeObject);[0m
[38;2;248;248;242m    }[0m
[38;2;248;248;242m    [0m
[38;2;248;248;242m    if (obj && typeof obj === 'object') {[0m
[38;2;248;248;242m      const sanitizedObj = {};[0m
[38;2;248;248;242m      for (const [key, value] of Object.entries(obj)) {[0m
[38;2;248;248;242m        sanitizedObj[key] = sanitizeObject(value);[0m
[38;2;248;248;242m      }[0m
[38;2;248;248;242m      return sanitizedObj;[0m
[38;2;248;248;242m    }[0m
[38;2;248;248;242m    [0m
[38;2;248;248;242m    return sanitizeString(obj);[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  return sanitizeObject(sanitized);[0m
[38;2;248;248;242m}[0m

[38;2;248;248;242m/**[0m
[38;2;248;248;242m * API Response Validator[0m
[38;2;248;248;242m * Validates API responses for security issues[0m
[38;2;248;248;242m */[0m
[38;2;248;248;242mexport function validateAPIResponse(response, expectedSchema = {}) {[0m
[38;2;248;248;242m  const validation = {[0m
[38;2;248;248;242m    secure: true,[0m
[38;2;248;248;242m    issues: [],[0m
[38;2;248;248;242m    sanitized: null[0m
[38;2;248;248;242m  };[0m

[38;2;248;248;242m  try {[0m
[38;2;248;248;242m    // Check for proper Content-Type[0m
[38;2;248;248;242m    const contentType = response.headers?.get?.('content-type') || '';[0m
[38;2;248;248;242m    if (!contentType.includes('application/json')) {[0m
[38;2;248;248;242m      validation.issues.push('Unexpected content type');[0m
[38;2;248;248;242m    }[0m

[38;2;248;248;242m    // Parse and validate JSON[0m
[38;2;248;248;242m    const data = typeof response === 'string' ? JSON.parse(response) : response;[0m
[38;2;248;248;242m    [0m
[38;2;248;248;242m    // Check for dangerous content in response[0m
[38;2;248;248;242m    const jsonString = JSON.stringify(data);[0m
[38;2;248;248;242m    if (!validateXSSPrevention(jsonString)) {[0m
[38;2;248;248;242m      validation.issues.push('Potential XSS content in response');[0m
[38;2;248;248;242m      validation.secure = false;[0m
[38;2;248;248;242m    }[0m

[38;2;248;248;242m    // Sanitize the response[0m
[38;2;248;248;242m    validation.sanitized = sanitizeChartData(data);[0m

[38;2;248;248;242m  } catch (error) {[0m
[38;2;248;248;242m    validation.issues.push(`JSON parsing error: ${error.message}`);[0m
[38;2;248;248;242m    validation.secure = false;[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  return validation;[0m
[38;2;248;248;242m}[0m

[38;2;248;248;242m/**[0m
[38;2;248;248;242m * WebSocket Message Validator[0m
[38;2;248;248;242m * Validates WebSocket messages for security[0m
[38;2;248;248;242m */[0m
[38;2;248;248;242mexport function validateWebSocketMessage(message) {[0m
[38;2;248;248;242m  const validation = {[0m
[38;2;248;248;242m    secure: true,[0m
[38;2;248;248;242m    issues: [],[0m
[38;2;248;248;242m    sanitized: null[0m
[38;2;248;248;242m  };[0m

[38;2;248;248;242m  try {[0m
[38;2;248;248;242m    const data = typeof message === 'string' ? JSON.parse(message) : message;[0m
[38;2;248;248;242m    [0m
[38;2;248;248;242m    // Validate message structure[0m
[38;2;248;248;242m    if (!data.type || typeof data.type !== 'string') {[0m
[38;2;248;248;242m      validation.issues.push('Invalid message structure');[0m
[38;2;248;248;242m    }[0m

[38;2;248;248;242m    // Check for XSS in message content[0m
[38;2;248;248;242m    const messageString = JSON.stringify(data);[0m
[38;2;248;248;242m    if (!validateXSSPrevention(messageString)) {[0m
[38;2;248;248;242m      validation.issues.push('Potential XSS content in WebSocket message');[0m
[38;2;248;248;242m      validation.secure = false;[0m
[38;2;248;248;242m    }[0m

[38;2;248;248;242m    // Sanitize the message[0m
[38;2;248;248;242m    validation.sanitized = sanitizeChartData(data);[0m

[38;2;248;248;242m  } catch (error) {[0m
[38;2;248;248;242m    validation.issues.push(`Message parsing error: ${error.message}`);[0m
[38;2;248;248;242m    validation.secure = false;[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  return validation;[0m
[38;2;248;248;242m}[0m

[38;2;248;248;242m/**[0m
[38;2;248;248;242m * URL Validator[0m
[38;2;248;248;242m * Validates URLs for security issues[0m
[38;2;248;248;242m */[0m
[38;2;248;248;242mexport function validateURL(url) {[0m
[38;2;248;248;242m  try {[0m
[38;2;248;248;242m    const urlObj = new URL(url);[0m
[38;2;248;248;242m    [0m
[38;2;248;248;242m    // Check for safe protocols[0m
[38;2;248;248;242m    const safeProtocols = ['http:', 'https:', 'ws:', 'wss:'];[0m
[38;2;248;248;242m    if (!safeProtocols.includes(urlObj.protocol)) {[0m
[38;2;248;248;242m      return {[0m
[38;2;248;248;242m        valid: false,[0m
[38;2;248;248;242m        issue: `Unsafe protocol: ${urlObj.protocol}`[0m
[38;2;248;248;242m      };[0m
[38;2;248;248;242m    }[0m

[38;2;248;248;242m    // Check for localhost/internal IPs (basic check)[0m
[38;2;248;248;242m    const hostname = urlObj.hostname.toLowerCase();[0m
[38;2;248;248;242m    const internalHosts = ['localhost', '127.0.0.1', '0.0.0.0'];[0m
[38;2;248;248;242m    [0m
[38;2;248;248;242m    return {[0m
[38;2;248;248;242m      valid: true,[0m
[38;2;248;248;242m      internal: internalHosts.includes(hostname) || hostname.startsWith('192.168.'),[0m
[38;2;248;248;242m      protocol: urlObj.protocol,[0m
[38;2;248;248;242m      hostname: hostname[0m
[38;2;248;248;242m    };[0m

[38;2;248;248;242m  } catch (error) {[0m
[38;2;248;248;242m    return {[0m
[38;2;248;248;242m      valid: false,[0m
[38;2;248;248;242m      issue: `Invalid URL: ${error.message}`[0m
[38;2;248;248;242m    };[0m
[38;2;248;248;242m  }[0m
[38;2;248;248;242m}[0m

[38;2;248;248;242m/**[0m
[38;2;248;248;242m * Chart Configuration Validator[0m
[38;2;248;248;242m * Validates Chart.js configuration for security issues[0m
[38;2;248;248;242m */[0m
[38;2;248;248;242mexport function validateChartConfig(config) {[0m
[38;2;248;248;242m  const issues = [];[0m

[38;2;248;248;242m  // Check for unsafe options[0m
[38;2;248;248;242m  if (config.options?.plugins?.htmlLegend) {[0m
[38;2;248;248;242m    issues.push('HTML legend plugin may allow XSS');[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  // Check for unsafe callbacks[0m
[38;2;248;248;242m  const checkCallbacks = (obj, path = '') => {[0m
[38;2;248;248;242m    if (obj && typeof obj === 'object') {[0m
[38;2;248;248;242m      for (const [key, value] of Object.entries(obj)) {[0m
[38;2;248;248;242m        const currentPath = path ? `${path}.${key}` : key;[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        if (typeof value === 'function') {[0m
[38;2;248;248;242m          // Functions should be defined, not from strings[0m
[38;2;248;248;242m          if (value.toString().includes('eval') || value.toString().includes('Function(')) {[0m
[38;2;248;248;242m            issues.push(`Unsafe function at ${currentPath}`);[0m
[38;2;248;248;242m          }[0m
[38;2;248;248;242m        } else if (typeof value === 'object') {[0m
[38;2;248;248;242m          checkCallbacks(value, currentPath);[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      }[0m
[38;2;248;248;242m    }[0m
[38;2;248;248;242m  };[0m

[38;2;248;248;242m  checkCallbacks(config);[0m

[38;2;248;248;242m  return {[0m
[38;2;248;248;242m    secure: issues.length === 0,[0m
[38;2;248;248;242m    issues: issues[0m
[38;2;248;248;242m  };[0m
[38;2;248;248;242m}[0m

[38;2;248;248;242m/**[0m
[38;2;248;248;242m * Rate Limiting Validator[0m
[38;2;248;248;242m * Checks for proper rate limiting implementation[0m
[38;2;248;248;242m */[0m
[38;2;248;248;242mexport function validateRateLimit(requests, timeWindow = 60000, maxRequests = 100) {[0m
[38;2;248;248;242m  const now = Date.now();[0m
[38;2;248;248;242m  const recentRequests = requests.filter(req => now - req.timestamp < timeWindow);[0m
[38;2;248;248;242m  [0m
[38;2;248;248;242m  return {[0m
[38;2;248;248;242m    withinLimit: recentRequests.length <= maxRequests,[0m
[38;2;248;248;242m    currentCount: recentRequests.length,[0m
[38;2;248;248;242m    maxAllowed: maxRequests,[0m
[38;2;248;248;242m    timeWindow: timeWindow[0m
[38;2;248;248;242m  };[0m
[38;2;248;248;242m}[0m

[38;2;248;248;242m/**[0m
[38;2;248;248;242m * Token Validator[0m
[38;2;248;248;242m * Validates authentication tokens[0m
[38;2;248;248;242m */[0m
[38;2;248;248;242mexport function validateAuthToken(token) {[0m
[38;2;248;248;242m  if (!token || typeof token !== 'string') {[0m
[38;2;248;248;242m    return { valid: false, issue: 'No token provided' };[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  // Basic JWT structure check[0m
[38;2;248;248;242m  const parts = token.split('.');[0m
[38;2;248;248;242m  if (parts.length !== 3) {[0m
[38;2;248;248;242m    return { valid: false, issue: 'Invalid token structure' };[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  try {[0m
[38;2;248;248;242m    // Decode header and payload (not verifying signature in tests)[0m
[38;2;248;248;242m    const header = JSON.parse(atob(parts[0]));[0m
[38;2;248;248;242m    const payload = JSON.parse(atob(parts[1]));[0m

[38;2;248;248;242m    // Check expiration[0m
[38;2;248;248;242m    if (payload.exp && payload.exp < Date.now() / 1000) {[0m
[38;2;248;248;242m      return { valid: false, issue: 'Token expired' };[0m
[38;2;248;248;242m    }[0m

[38;2;248;248;242m    return {[0m
[38;2;248;248;242m      valid: true,[0m
[38;2;248;248;242m      header: header,[0m
[38;2;248;248;242m      payload: payload[0m
[38;2;248;248;242m    };[0m

[38;2;248;248;242m  } catch (error) {[0m
[38;2;248;248;242m    return {[0m
[38;2;248;248;242m      valid: false,[0m
[38;2;248;248;242m      issue: `Token parsing error: ${error.message}`[0m
[38;2;248;248;242m    };[0m
[38;2;248;248;242m  }[0m
[38;2;248;248;242m}[0m

[38;2;248;248;242m/**[0m
[38;2;248;248;242m * Security Test Suite[0m
[38;2;248;248;242m * Comprehensive security testing for Chart.js integration[0m
[38;2;248;248;242m */[0m
[38;2;248;248;242mexport class SecurityTestSuite {[0m
[38;2;248;248;242m  constructor() {[0m
[38;2;248;248;242m    this.results = {[0m
[38;2;248;248;242m      xss: [],[0m
[38;2;248;248;242m      sanitization: [],[0m
[38;2;248;248;242m      csp: [],[0m
[38;2;248;248;242m      api: [],[0m
[38;2;248;248;242m      websocket: [],[0m
[38;2;248;248;242m      config: [][0m
[38;2;248;248;242m    };[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  testXSSPrevention(inputs) {[0m
[38;2;248;248;242m    const results = inputs.map(input => ({[0m
[38;2;248;248;242m      input: input,[0m
[38;2;248;248;242m      safe: validateXSSPrevention(input)[0m
[38;2;248;248;242m    }));[0m
[38;2;248;248;242m    [0m
[38;2;248;248;242m    this.results.xss.push(...results);[0m
[38;2;248;248;242m    return results;[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  testInputSanitization(inputs) {[0m
[38;2;248;248;242m    const results = inputs.map(input => ({[0m
[38;2;248;248;242m      input: input,[0m
[38;2;248;248;242m      sanitized: validateInputSanitization(input)[0m
[38;2;248;248;242m    }));[0m
[38;2;248;248;242m    [0m
[38;2;248;248;242m    this.results.sanitization.push(...results);[0m
[38;2;248;248;242m    return results;[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  testAPIResponse(response) {[0m
[38;2;248;248;242m    const result = validateAPIResponse(response);[0m
[38;2;248;248;242m    this.results.api.push(result);[0m
[38;2;248;248;242m    return result;[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  testWebSocketMessage(message) {[0m
[38;2;248;248;242m    const result = validateWebSocketMessage(message);[0m
[38;2;248;248;242m    this.results.websocket.push(result);[0m
[38;2;248;248;242m    return result;[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  testChartConfig(config) {[0m
[38;2;248;248;242m    const result = validateChartConfig(config);[0m
[38;2;248;248;242m    this.results.config.push(result);[0m
[38;2;248;248;242m    return result;[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  getSummary() {[0m
[38;2;248;248;242m    const categories = Object.keys(this.results);[0m
[38;2;248;248;242m    const summary = {};[0m

[38;2;248;248;242m    categories.forEach(category => {[0m
[38;2;248;248;242m      const tests = this.results[category];[0m
[38;2;248;248;242m      const passed = tests.filter(test => test.safe || test.sanitized || test.secure).length;[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      summary[category] = {[0m
[38;2;248;248;242m        total: tests.length,[0m
[38;2;248;248;242m        passed: passed,[0m
[38;2;248;248;242m        failed: tests.length - passed,[0m
[38;2;248;248;242m        passRate: tests.length > 0 ? (passed / tests.length) * 100 : 0[0m
[38;2;248;248;242m      };[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    return summary;[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  getResults() {[0m
[38;2;248;248;242m    return { ...this.results };[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  clear() {[0m
[38;2;248;248;242m    Object.keys(this.results).forEach(key => {[0m
[38;2;248;248;242m      this.results[key] = [];[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  }[0m
[38;2;248;248;242m}[0m
