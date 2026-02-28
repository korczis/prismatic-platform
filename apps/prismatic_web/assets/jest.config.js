/**
 * Jest Configuration for Academy JavaScript Tests
 *
 * Optimized for testing Alpine.js components and Chart.js integration
 * with comprehensive coverage reporting and performance optimization.
 */

module.exports = {
  // Test environment
  testEnvironment: 'jsdom',

  // Setup files
  setupFilesAfterEnv: ['<rootDir>/js/__tests__/setup.js'],

  // Test patterns
  testMatch: [
    '<rootDir>/js/__tests__/**/*.test.js',
    '<rootDir>/js/__tests__/**/*.spec.js'
  ],

  // Module paths
  moduleNameMapping: {
    '^@/(.*)$': '<rootDir>/js/$1'
  },

  // Coverage configuration
  collectCoverage: true,
  coverageDirectory: 'coverage',
  coverageReporters: [
    'text',
    'lcov',
    'html',
    'json'
  ],

  // Coverage collection patterns
  collectCoverageFrom: [
    'js/academy_*.js',
    '!js/__tests__/**',
    '!js/test/**',
    '!node_modules/**',
    '!coverage/**'
  ],

  // Strict coverage thresholds for 100% coverage
  coverageThreshold: {
    global: {
      branches: 100,
      functions: 100,
      lines: 100,
      statements: 100
    },
    './js/academy_components.js': {
      branches: 100,
      functions: 100,
      lines: 100,
      statements: 100
    },
    './js/academy_dashboard.js': {
      branches: 100,
      functions: 100,
      lines: 100,
      statements: 100
    }
  },

  // Test timeout (10 seconds)
  testTimeout: 10000,

  // Transform configuration
  transform: {
    '^.+\\.js$': 'babel-jest'
  },

  // Module file extensions
  moduleFileExtensions: ['js', 'json'],

  // Clear mocks between tests
  clearMocks: true,
  resetMocks: true,
  restoreMocks: true,

  // Verbose output for debugging
  verbose: true,

  // Error handling
  errorOnDeprecated: true,

  // Performance optimization
  maxWorkers: '50%',

  // Test result processor
  testResultsProcessor: undefined,

  // Watch plugins for better development experience
  watchPlugins: [
    'jest-watch-typeahead/filename',
    'jest-watch-typeahead/testname'
  ],

  // Global setup and teardown
  globalSetup: undefined,
  globalTeardown: undefined,

  // Mock patterns
  unmockedModulePathPatterns: [
    'node_modules/.*'
  ],

  // Reporters for CI/CD integration
  reporters: [
    'default',
    ['jest-junit', {
      outputDirectory: 'coverage',
      outputName: 'junit.xml',
      classNameTemplate: '{classname}',
      titleTemplate: '{title}',
      ancestorSeparator: ' › ',
      usePathForSuiteName: true
    }]
  ],

  // Test environment options
  testEnvironmentOptions: {
    url: 'http://localhost:4000'
  },

  // Ignore patterns
  testPathIgnorePatterns: [
    '/node_modules/',
    '/coverage/',
    '/priv/',
    '/deps/'
  ],

  // Coverage ignore patterns
  coveragePathIgnorePatterns: [
    '/node_modules/',
    '/coverage/',
    '/js/__tests__/',
    '/js/test/',
    '/priv/',
    '/deps/'
  ],

  // Force exit after tests complete
  forceExit: false,

  // Detect open handles
  detectOpenHandles: true,

  // Notify mode
  notify: false,

  // Bail after first test failure (useful for CI)
  bail: 0,

  // Cache directory
  cacheDirectory: '/tmp/jest_cache',

  // Projects for multi-project setup (future extension)
  projects: undefined,

  // Runner for parallel test execution
  runner: 'jest-runner',

  // Display name for multi-project setup
  displayName: {
    name: 'Academy JavaScript Tests',
    color: 'blue'
  }
};