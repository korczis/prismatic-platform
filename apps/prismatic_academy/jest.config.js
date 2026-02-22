/**
 * Jest configuration for Prismatic Academy JavaScript testing
 * Covers Chart.js hooks, Alpine.js components, and frontend interactions
 */

module.exports = {
  // Test environment
  testEnvironment: 'jsdom',

  // Test file patterns
  testMatch: [
    '**/assets/js/**/__tests__/**/*.js',
    '**/assets/js/**/*.test.js',
    '**/assets/js/**/*.spec.js'
  ],

  // Coverage configuration
  collectCoverage: true,
  collectCoverageFrom: [
    'assets/js/**/*.js',
    '!assets/js/**/*.test.js',
    '!assets/js/**/*.spec.js',
    '!assets/js/vendor/**',
    '!**/node_modules/**'
  ],

  coverageDirectory: 'coverage/javascript',
  coverageReporters: [
    'text',
    'text-summary',
    'html',
    'lcov',
    'clover'
  ],

  // Coverage thresholds - Academy requires 100% coverage
  coverageThreshold: {
    global: {
      branches: 100,
      functions: 100,
      lines: 100,
      statements: 100
    }
  },

  // Setup files
  setupFilesAfterEnv: [
    '<rootDir>/assets/js/__tests__/setup.js'
  ],

  // Module name mapping
  moduleNameMapping: {
    '^@/(.*)$': '<rootDir>/assets/js/$1'
  },

  // Transform configuration
  transform: {
    '^.+\\.js$': 'babel-jest'
  },

  // Global configuration
  globals: {
    'process.env.NODE_ENV': 'test'
  },

  // Mock configuration
  clearMocks: true,
  restoreMocks: true,

  // Verbose output for detailed test results
  verbose: true,

  // Test timeout
  testTimeout: 10000,

  // Error handling
  errorOnDeprecated: true,

  // Notification configuration
  notify: false,  // Disable notifications in CI

  // Force exit after tests complete
  forceExit: true,

  // Detect open handles
  detectOpenHandles: true
};