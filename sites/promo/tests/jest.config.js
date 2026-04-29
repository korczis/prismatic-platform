/**
 * Jest Configuration for Comprehensive Chart.js Integration Test Suite
 *
 * NMND Compliance Configuration:
 * - Unit, Integration, Performance, Security, Error Conditions testing
 * - High coverage thresholds with comprehensive reporting
 * - Performance optimization for Chart.js and real data endpoints
 * - CI/CD integration support with security validation
 * - Chart.js/p5.js coexistence testing
 */

module.exports = {
  // Test environment
  testEnvironment: 'jsdom',
  testEnvironmentOptions: {
    url: 'http://localhost:3000',
    userAgent: 'jest'
  },

  // Setup files
  setupFilesAfterEnv: ['<rootDir>/setup.js'],

  // Test file discovery
  testMatch: [
    '<rootDir>/unit/**/*.test.js',
    '<rootDir>/unit/**/*.spec.js',
    '<rootDir>/integration/**/*.test.js',
    '<rootDir>/integration/**/*.spec.js',
    '<rootDir>/error-conditions/**/*.test.js',
    '<rootDir>/compatibility/**/*.test.js',
    '<rootDir>/performance/**/*.test.js',
    '<rootDir>/accessibility/**/*.test.js',
    // E2E tests run separately with Playwright
    '!<rootDir>/e2e/**/*'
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
    'static/js/vendor/chart.umd.min.js',
    'tests/utils/**/*.js',
    '!**/node_modules/**',
    '!**/tests/**/*.test.js',
    '!**/coverage/**',
    '!**/vendor/three*.js',
    '!**/vendor/alpine*.js',
    '!**/vendor/flowbite*.js',
    '!**/vendor/prism*.js'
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
    '^@/(.*)$': '<rootDir>/../static/$1',
    '^@tests/(.*)$': '<rootDir>/$1',
    '^@utils/(.*)$': '<rootDir>/utils/$1'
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
      pageTitle: 'Chart.js Integration Test Results',
      logoImgPath: undefined,
      hideIcon: true
    }],
    ['jest-junit', {
      outputDirectory: './test-artifacts',
      outputName: 'junit.xml',
      suiteName: 'Chart.js Integration Test Suite',
      includeConsoleOutput: true,
      includeShortConsoleOutput: false
    }]
  ],

  // Global configuration
  globals: {
    'jest-environment-jsdom': {
      userAgent: 'Jest/Chart-Integration-Tests'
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
  testResultsProcessor: '<rootDir>/utils/results-processor.js'
};
