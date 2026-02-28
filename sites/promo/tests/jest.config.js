/**
 * Jest Configuration for Comprehensive Glossary Test Suite
 *
 * Optimized for bulletproof testing across all domains:
 * - Unit, Integration, Error Conditions, Compatibility, Performance, Accessibility
 * - High coverage thresholds with comprehensive reporting
 * - Performance optimization for large test suites
 * - CI/CD integration support
 */

module.exports = {
  // Test environment
  testEnvironment: 'jsdom',
  testEnvironmentOptions: {
    url: 'http://localhost:3000',
    userAgent: 'jest'
  },

  // Setup files
  setupFilesAfterEnv: ['<rootDir>/tests/setup.js'],

  // Test file discovery
  testMatch: [
    '<rootDir>/tests/unit/**/*.test.js',
    '<rootDir>/tests/integration/**/*.test.js',
    '<rootDir>/tests/error-conditions/**/*.test.js',
    '<rootDir>/tests/compatibility/**/*.test.js',
    '<rootDir>/tests/performance/**/*.test.js',
    '<rootDir>/tests/accessibility/**/*.test.js',
    // E2E tests run separately with Playwright
    '!<rootDir>/tests/e2e/**/*'
  ],

  // Test execution
  testTimeout: 30000, // Increased for comprehensive tests
  maxWorkers: '50%', // Optimize for CI/CD environments
  maxConcurrency: 10,

  // Coverage configuration
  collectCoverage: true,
  collectCoverageFrom: [
    'static/js/glossary-hover-system.js',
    'static/js/glossary-data.js',
    '!**/node_modules/**',
    '!**/tests/**',
    '!**/coverage/**'
  ],

  // High coverage thresholds for bulletproof system
  coverageThreshold: {
    global: {
      branches: 90,      // 90% branch coverage
      functions: 95,     // 95% function coverage
      lines: 95,         // 95% line coverage
      statements: 95     // 95% statement coverage
    },
    // Per-file thresholds for critical components
    'static/js/glossary-hover-system.js': {
      branches: 95,
      functions: 100,
      lines: 98,
      statements: 98
    }
  },

  // Coverage reporting
  coverageReporters: [
    'text',           // Console output
    'html',           // Interactive HTML report
    'lcov',           // LCOV format for CI/CD
    'json',           // JSON format for custom processing
    'text-summary',   // Brief summary
    'cobertura'       // GitLab CI compatible
  ],
  coverageDirectory: '<rootDir>/test-artifacts/coverage',

  // Module resolution
  moduleNameMapper: {
    '^@/(.*)$': '<rootDir>/static/$1',
    '^@tests/(.*)$': '<rootDir>/tests/$1',
    '^@utils/(.*)$': '<rootDir>/tests/utils/$1'
  },

  // Test patterns and organization
  testPathIgnorePatterns: [
    '/node_modules/',
    '/test-artifacts/',
    '/coverage/',
    '/e2e/' // E2E tests use Playwright
  ],

  // Error handling and reporting
  errorOnDeprecated: true,
  verbose: true,
  silent: false,
  bail: 0, // Continue running all tests even if some fail

  // Performance optimization
  cache: true,
  cacheDirectory: '<rootDir>/.jest-cache',
  clearMocks: true,
  restoreMocks: true,
  resetModules: true,

  // Reporters for different environments
  reporters: [
    'default',
    ['jest-html-reporters', {
      publicPath: './test-artifacts',
      filename: 'jest-report.html',
      openReport: false,
      pageTitle: 'Glossary Test Results',
      logoImgPath: undefined,
      hideIcon: true
    }],
    ['jest-junit', {
      outputDirectory: './test-artifacts',
      outputName: 'junit.xml',
      suiteName: 'Glossary Test Suite',
      includeConsoleOutput: true,
      includeShortConsoleOutput: false
    }]
  ],

  // Global configuration
  globals: {
    'jest-environment-jsdom': {
      userAgent: 'Jest/Glossary-Tests'
    }
  },

  // Transform configuration
  transform: {
    '^.+\\.js$': 'babel-jest'
  },
  transformIgnorePatterns: [
    'node_modules/(?!(alpinejs|@alpinejs)/)'
  ],

  // Test result processor for custom analysis
  testResultsProcessor: '<rootDir>/tests/utils/results-processor.js'
};
