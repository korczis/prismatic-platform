#!/usr/bin/env node

/**
 * Test Runner - Complete Test Orchestration Script for Glossary System
 *
 * Comprehensive test orchestration covering:
 * - Sequential and parallel test execution
 * - Environment setup and teardown
 * - Test result aggregation and reporting
 * - Coverage analysis and reporting
 * - Performance metrics collection
 * - Error handling and recovery
 * - CI/CD integration support
 * - Test artifact management
 */

const fs = require('fs').promises;
const path = require('path');
const { spawn, exec } = require('child_process');
const util = require('util');

const execAsync = util.promisify(exec);

// Test configuration
const TEST_CONFIG = {
  // Test suites in order of execution
  testSuites: [
    {
      name: 'Unit Tests',
      pattern: 'tests/unit/**/*.test.js',
      parallel: true,
      required: true,
      timeout: 30000
    },
    {
      name: 'Integration Tests',
      pattern: 'tests/integration/**/*.test.js',
      parallel: true,
      required: true,
      timeout: 60000
    },
    {
      name: 'Error Condition Tests',
      pattern: 'tests/error-conditions/**/*.test.js',
      parallel: true,
      required: true,
      timeout: 45000
    },
    {
      name: 'Cross-Browser Compatibility Tests',
      pattern: 'tests/compatibility/**/*.test.js',
      parallel: true,
      required: true,
      timeout: 60000
    },
    {
      name: 'Performance Tests',
      pattern: 'tests/performance/**/*.test.js',
      parallel: false, // Run sequentially for accurate measurements
      required: true,
      timeout: 120000
    },
    {
      name: 'Accessibility Tests',
      pattern: 'tests/accessibility/**/*.test.js',
      parallel: true,
      required: true,
      timeout: 90000
    },
    {
      name: 'End-to-End Tests',
      pattern: 'tests/e2e/**/*.test.js',
      parallel: false, // E2E tests run sequentially
      required: false, // Optional if browser environment not available
      timeout: 300000
    }
  ],

  // Coverage thresholds
  coverage: {
    statements: 95,
    branches: 90,
    functions: 95,
    lines: 95
  },

  // Performance thresholds
  performance: {
    maxTestDuration: 300000, // 5 minutes total
    maxSuiteDuration: 120000, // 2 minutes per suite
    maxMemoryUsage: 512 * 1024 * 1024, // 512MB
    warningThreshold: 0.8 // 80% of max
  },

  // Output configuration
  output: {
    verbose: process.env.VERBOSE === 'true',
    junit: process.env.JUNIT === 'true',
    coverage: process.env.COVERAGE !== 'false',
    performance: process.env.PERFORMANCE !== 'false',
    artifacts: process.env.ARTIFACTS_DIR || './test-artifacts'
  }
};

class TestRunner {
  constructor() {
    this.results = {
      suites: [],
      summary: {
        total: 0,
        passed: 0,
        failed: 0,
        skipped: 0,
        duration: 0,
        coverage: null,
        performance: null
      },
      startTime: Date.now(),
      errors: []
    };

    this.artifactsDir = TEST_CONFIG.output.artifacts;
  }

  async run() {
    try {
      console.log('🧪 Starting Comprehensive Glossary Test Suite');
      console.log('===============================================\n');

      await this.setupEnvironment();
      await this.runAllTestSuites();
      await this.generateReports();
      await this.cleanup();

      this.printSummary();
      process.exit(this.results.summary.failed > 0 ? 1 : 0);

    } catch (error) {
      console.error('❌ Test runner failed:', error.message);
      console.error(error.stack);
      process.exit(1);
    }
  }

  async setupEnvironment() {
    console.log('🔧 Setting up test environment...');

    // Create artifacts directory
    try {
      await fs.mkdir(this.artifactsDir, { recursive: true });
    } catch (error) {
      if (error.code !== 'EEXIST') throw error;
    }

    // Check Node.js version
    const nodeVersion = process.version;
    if (!this.isVersionSupported(nodeVersion)) {
      throw new Error(`Node.js version ${nodeVersion} is not supported. Requires 14.0.0 or higher.`);
    }

    // Check for required dependencies
    await this.checkDependencies();

    // Setup test environment variables
    process.env.NODE_ENV = 'test';
    process.env.TZ = 'UTC';

    console.log('✅ Environment setup complete\n');
  }

  isVersionSupported(version) {
    const major = parseInt(version.slice(1).split('.')[0]);
    return major >= 14;
  }

  async checkDependencies() {
    const requiredPackages = ['jest'];
    const optionalPackages = ['@playwright/test'];

    for (const pkg of requiredPackages) {
      try {
        require.resolve(pkg);
      } catch (error) {
        throw new Error(`Required package '${pkg}' is not installed. Run: npm install ${pkg}`);
      }
    }

    for (const pkg of optionalPackages) {
      try {
        require.resolve(pkg);
        console.log(`✅ Optional package '${pkg}' available`);
      } catch (error) {
        console.log(`⚠️  Optional package '${pkg}' not available - some tests may be skipped`);
      }
    }
  }

  async runAllTestSuites() {
    console.log('🏃 Running test suites...\n');

    for (const suite of TEST_CONFIG.testSuites) {
      const suiteResult = await this.runTestSuite(suite);
      this.results.suites.push(suiteResult);

      // Aggregate results
      this.results.summary.total += suiteResult.tests.total;
      this.results.summary.passed += suiteResult.tests.passed;
      this.results.summary.failed += suiteResult.tests.failed;
      this.results.summary.skipped += suiteResult.tests.skipped;

      // Stop on required suite failure
      if (suite.required && suiteResult.tests.failed > 0) {
        if (!this.shouldContinueOnFailure()) {
          console.log(`❌ Required suite '${suite.name}' failed. Stopping execution.`);
          break;
        }
      }
    }

    this.results.summary.duration = Date.now() - this.results.startTime;
  }

  shouldContinueOnFailure() {
    return process.env.CONTINUE_ON_FAILURE === 'true';
  }

  async runTestSuite(suite) {
    const startTime = Date.now();
    const result = {
      name: suite.name,
      pattern: suite.pattern,
      startTime,
      endTime: null,
      duration: 0,
      status: 'running',
      tests: {
        total: 0,
        passed: 0,
        failed: 0,
        skipped: 0
      },
      coverage: null,
      performance: null,
      artifacts: [],
      errors: []
    };

    try {
      console.log(`📋 Running: ${suite.name}`);
      console.log(`   Pattern: ${suite.pattern}`);
      console.log(`   Parallel: ${suite.parallel}`);
      console.log(`   Required: ${suite.required}`);

      // Check if test files exist
      const testFiles = await this.findTestFiles(suite.pattern);
      if (testFiles.length === 0) {
        console.log(`   ⚠️  No test files found for pattern: ${suite.pattern}`);
        result.status = 'skipped';
        return result;
      }

      console.log(`   Files: ${testFiles.length} found`);

      // Run the tests
      const testOutput = await this.executeTests(suite, testFiles);

      // Parse test results
      result.tests = this.parseTestOutput(testOutput);
      result.status = result.tests.failed === 0 ? 'passed' : 'failed';

      // Collect coverage if enabled
      if (TEST_CONFIG.output.coverage && suite.name === 'Unit Tests') {
        result.coverage = await this.collectCoverage();
      }

      // Collect performance metrics if enabled
      if (TEST_CONFIG.output.performance && suite.name === 'Performance Tests') {
        result.performance = await this.collectPerformanceMetrics(testOutput);
      }

      console.log(`   ✅ ${result.tests.passed} passed, ❌ ${result.tests.failed} failed, ⏭️  ${result.tests.skipped} skipped`);

    } catch (error) {
      result.status = 'error';
      result.errors.push({
        message: error.message,
        stack: error.stack,
        timestamp: Date.now()
      });

      console.log(`   💥 Suite execution failed: ${error.message}`);

      if (!suite.required) {
        console.log(`   ℹ️  Continuing (suite not required)`);
      }
    } finally {
      result.endTime = Date.now();
      result.duration = result.endTime - startTime;

      // Save suite artifacts
      await this.saveSuiteArtifacts(result);

      console.log(`   ⏱️  Duration: ${this.formatDuration(result.duration)}\n`);
    }

    return result;
  }

  async findTestFiles(pattern) {
    const globPattern = pattern.replace('tests/', path.join(__dirname, '/'));

    try {
      // Simple glob implementation using fs
      const baseDir = path.dirname(globPattern);
      const filePattern = path.basename(globPattern);

      const files = await this.walkDirectory(baseDir, filePattern);
      return files.sort();
    } catch (error) {
      console.log(`Warning: Could not find test files for pattern ${pattern}`);
      return [];
    }
  }

  async walkDirectory(dir, pattern) {
    const files = [];

    try {
      const entries = await fs.readdir(dir, { withFileTypes: true });

      for (const entry of entries) {
        const fullPath = path.join(dir, entry.name);

        if (entry.isDirectory()) {
          // Recursively search subdirectories
          const subFiles = await this.walkDirectory(fullPath, pattern);
          files.push(...subFiles);
        } else if (entry.isFile() && this.matchesPattern(entry.name, pattern)) {
          files.push(fullPath);
        }
      }
    } catch (error) {
      // Directory doesn't exist or can't be read
    }

    return files;
  }

  matchesPattern(filename, pattern) {
    // Simple pattern matching - convert glob pattern to regex
    const regexPattern = pattern
      .replace(/\./g, '\\.')
      .replace(/\*/g, '.*')
      .replace(/\?/g, '.');

    const regex = new RegExp(`^${regexPattern}$`);
    return regex.test(filename);
  }

  async executeTests(suite, testFiles) {
    const isE2E = suite.pattern.includes('e2e');

    if (isE2E) {
      // Try to run with Playwright
      try {
        return await this.runPlaywrightTests(testFiles);
      } catch (error) {
        console.log(`   ⚠️  Playwright not available, skipping E2E tests: ${error.message}`);
        throw new Error('E2E tests require Playwright');
      }
    } else {
      // Run with Jest
      return await this.runJestTests(suite, testFiles);
    }
  }

  async runJestTests(suite, testFiles) {
    const jestConfig = {
      testMatch: testFiles,
      testTimeout: suite.timeout,
      maxWorkers: suite.parallel ? '50%' : 1,
      verbose: TEST_CONFIG.output.verbose,
      collectCoverage: TEST_CONFIG.output.coverage && suite.name === 'Unit Tests',
      coverageDirectory: path.join(this.artifactsDir, 'coverage'),
      coverageThreshold: TEST_CONFIG.coverage
    };

    // Create temporary Jest config file
    const configPath = path.join(this.artifactsDir, `jest.${suite.name.replace(/\s+/g, '_')}.config.js`);
    await fs.writeFile(configPath, `module.exports = ${JSON.stringify(jestConfig, null, 2)};`);

    try {
      const { stdout, stderr } = await execAsync(
        `npx jest --config "${configPath}" --passWithNoTests`,
        {
          timeout: suite.timeout + 10000,
          maxBuffer: 10 * 1024 * 1024 // 10MB buffer
        }
      );

      return stdout + '\n' + stderr;
    } catch (error) {
      // Jest returns non-zero exit code on test failures, which is expected
      return error.stdout + '\n' + error.stderr;
    }
  }

  async runPlaywrightTests(testFiles) {
    try {
      const { stdout, stderr } = await execAsync(
        `npx playwright test ${testFiles.join(' ')}`,
        {
          timeout: 300000, // 5 minutes
          maxBuffer: 10 * 1024 * 1024
        }
      );

      return stdout + '\n' + stderr;
    } catch (error) {
      return error.stdout + '\n' + error.stderr;
    }
  }

  parseTestOutput(output) {
    const result = {
      total: 0,
      passed: 0,
      failed: 0,
      skipped: 0
    };

    // Parse Jest output
    const jestSummaryMatch = output.match(/Tests:\s+(\d+)\s+failed,\s+(\d+)\s+passed,\s+(\d+)\s+total/);
    if (jestSummaryMatch) {
      result.failed = parseInt(jestSummaryMatch[1]) || 0;
      result.passed = parseInt(jestSummaryMatch[2]) || 0;
      result.total = parseInt(jestSummaryMatch[3]) || 0;
      result.skipped = result.total - result.passed - result.failed;
      return result;
    }

    // Parse Playwright output
    const playwrightMatch = output.match(/(\d+)\s+passed.*?(\d+)\s+failed/);
    if (playwrightMatch) {
      result.passed = parseInt(playwrightMatch[1]) || 0;
      result.failed = parseInt(playwrightMatch[2]) || 0;
      result.total = result.passed + result.failed;
      return result;
    }

    // Fallback: count test descriptions
    const testMatches = output.match(/✓|✗|⏭/g);
    if (testMatches) {
      result.total = testMatches.length;
      result.passed = (output.match(/✓/g) || []).length;
      result.failed = (output.match(/✗/g) || []).length;
      result.skipped = (output.match(/⏭/g) || []).length;
    }

    return result;
  }

  async collectCoverage() {
    const coverageFile = path.join(this.artifactsDir, 'coverage', 'coverage-final.json');

    try {
      const coverageData = await fs.readFile(coverageFile, 'utf8');
      const coverage = JSON.parse(coverageData);

      // Calculate overall coverage percentages
      let totalStatements = 0;
      let coveredStatements = 0;
      let totalBranches = 0;
      let coveredBranches = 0;
      let totalFunctions = 0;
      let coveredFunctions = 0;
      let totalLines = 0;
      let coveredLines = 0;

      for (const file in coverage) {
        const fileCoverage = coverage[file];

        if (fileCoverage.s) {
          totalStatements += Object.keys(fileCoverage.s).length;
          coveredStatements += Object.values(fileCoverage.s).filter(count => count > 0).length;
        }

        if (fileCoverage.b) {
          for (const branchId in fileCoverage.b) {
            const branch = fileCoverage.b[branchId];
            totalBranches += branch.length;
            coveredBranches += branch.filter(count => count > 0).length;
          }
        }

        if (fileCoverage.f) {
          totalFunctions += Object.keys(fileCoverage.f).length;
          coveredFunctions += Object.values(fileCoverage.f).filter(count => count > 0).length;
        }
      }

      return {
        statements: totalStatements > 0 ? (coveredStatements / totalStatements) * 100 : 0,
        branches: totalBranches > 0 ? (coveredBranches / totalBranches) * 100 : 0,
        functions: totalFunctions > 0 ? (coveredFunctions / totalFunctions) * 100 : 0,
        lines: totalLines > 0 ? (coveredLines / totalLines) * 100 : 0
      };
    } catch (error) {
      console.log(`Warning: Could not collect coverage data: ${error.message}`);
      return null;
    }
  }

  async collectPerformanceMetrics(testOutput) {
    const metrics = {
      testDuration: 0,
      memoryUsage: process.memoryUsage(),
      performanceMarks: [],
      warnings: []
    };

    // Extract performance data from test output
    const durationMatch = testOutput.match(/Time:\s+([\d.]+)\s*s/);
    if (durationMatch) {
      metrics.testDuration = parseFloat(durationMatch[1]) * 1000;
    }

    // Check for performance warnings
    if (metrics.testDuration > TEST_CONFIG.performance.maxSuiteDuration * TEST_CONFIG.performance.warningThreshold) {
      metrics.warnings.push(`Test duration ${metrics.testDuration}ms exceeds warning threshold`);
    }

    if (metrics.memoryUsage.heapUsed > TEST_CONFIG.performance.maxMemoryUsage * TEST_CONFIG.performance.warningThreshold) {
      metrics.warnings.push(`Memory usage ${metrics.memoryUsage.heapUsed} bytes exceeds warning threshold`);
    }

    return metrics;
  }

  async saveSuiteArtifacts(result) {
    const artifactDir = path.join(this.artifactsDir, result.name.replace(/\s+/g, '_'));
    await fs.mkdir(artifactDir, { recursive: true });

    // Save result JSON
    const resultFile = path.join(artifactDir, 'result.json');
    await fs.writeFile(resultFile, JSON.stringify(result, null, 2));

    result.artifacts.push(resultFile);
  }

  async generateReports() {
    console.log('📊 Generating reports...');

    // Generate HTML report
    await this.generateHTMLReport();

    // Generate JUnit XML if requested
    if (TEST_CONFIG.output.junit) {
      await this.generateJUnitReport();
    }

    // Generate performance report
    if (TEST_CONFIG.output.performance) {
      await this.generatePerformanceReport();
    }

    console.log('✅ Reports generated\n');
  }

  async generateHTMLReport() {
    const reportHtml = this.createHTMLReport();
    const reportPath = path.join(this.artifactsDir, 'test-report.html');
    await fs.writeFile(reportPath, reportHtml);

    console.log(`📄 HTML Report: ${reportPath}`);
  }

  createHTMLReport() {
    const { summary, suites, startTime } = this.results;
    const endTime = startTime + summary.duration;

    return `
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Glossary Test Report</title>
    <style>
        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;
            margin: 0; padding: 20px; background: #f5f5f5;
        }
        .container { max-width: 1200px; margin: 0 auto; background: white; padding: 30px; border-radius: 8px; box-shadow: 0 2px 10px rgba(0,0,0,0.1); }
        .header { border-bottom: 2px solid #e0e0e0; padding-bottom: 20px; margin-bottom: 30px; }
        .summary { display: grid; grid-template-columns: repeat(auto-fit, minmax(200px, 1fr)); gap: 20px; margin-bottom: 30px; }
        .summary-card {
            padding: 20px; border-radius: 6px; text-align: center;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: white;
        }
        .summary-card.passed { background: linear-gradient(135deg, #4facfe 0%, #00f2fe 100%); }
        .summary-card.failed { background: linear-gradient(135deg, #f093fb 0%, #f5576c 100%); }
        .summary-card.skipped { background: linear-gradient(135deg, #ffecd2 0%, #fcb69f 100%); color: #333; }
        .summary-card h3 { margin: 0 0 10px 0; font-size: 24px; }
        .summary-card p { margin: 0; font-size: 14px; opacity: 0.9; }
        .suite {
            margin-bottom: 25px; border: 1px solid #e0e0e0; border-radius: 6px;
            background: white; overflow: hidden;
        }
        .suite-header {
            padding: 15px 20px; background: #f8f9fa; border-bottom: 1px solid #e0e0e0;
            display: flex; justify-content: space-between; align-items: center;
        }
        .suite-header h3 { margin: 0; color: #333; }
        .suite-status {
            padding: 4px 12px; border-radius: 20px; font-size: 12px; font-weight: 600;
            text-transform: uppercase;
        }
        .suite-status.passed { background: #d4edda; color: #155724; }
        .suite-status.failed { background: #f8d7da; color: #721c24; }
        .suite-status.skipped { background: #fff3cd; color: #856404; }
        .suite-status.error { background: #f5c6cb; color: #721c24; }
        .suite-body { padding: 20px; }
        .suite-stats {
            display: grid; grid-template-columns: repeat(auto-fit, minmax(120px, 1fr)); gap: 15px;
            margin-bottom: 15px;
        }
        .stat { text-align: center; }
        .stat-number { font-size: 20px; font-weight: 600; color: #333; }
        .stat-label { font-size: 12px; color: #666; text-transform: uppercase; }
        .coverage { margin-top: 15px; }
        .coverage-bar {
            background: #e0e0e0; height: 8px; border-radius: 4px; overflow: hidden;
            margin: 5px 0;
        }
        .coverage-fill { height: 100%; background: #28a745; transition: width 0.3s ease; }
        .timestamp { color: #666; font-size: 14px; }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>🧪 Glossary Test Report</h1>
            <p class="timestamp">
                Generated: ${new Date(endTime).toLocaleString()}<br>
                Duration: ${this.formatDuration(summary.duration)}
            </p>
        </div>

        <div class="summary">
            <div class="summary-card">
                <h3>${summary.total}</h3>
                <p>Total Tests</p>
            </div>
            <div class="summary-card passed">
                <h3>${summary.passed}</h3>
                <p>Passed</p>
            </div>
            <div class="summary-card failed">
                <h3>${summary.failed}</h3>
                <p>Failed</p>
            </div>
            <div class="summary-card skipped">
                <h3>${summary.skipped}</h3>
                <p>Skipped</p>
            </div>
        </div>

        ${suites.map(suite => `
            <div class="suite">
                <div class="suite-header">
                    <h3>${suite.name}</h3>
                    <span class="suite-status ${suite.status}">${suite.status}</span>
                </div>
                <div class="suite-body">
                    <div class="suite-stats">
                        <div class="stat">
                            <div class="stat-number">${suite.tests.total}</div>
                            <div class="stat-label">Total</div>
                        </div>
                        <div class="stat">
                            <div class="stat-number">${suite.tests.passed}</div>
                            <div class="stat-label">Passed</div>
                        </div>
                        <div class="stat">
                            <div class="stat-number">${suite.tests.failed}</div>
                            <div class="stat-label">Failed</div>
                        </div>
                        <div class="stat">
                            <div class="stat-number">${this.formatDuration(suite.duration)}</div>
                            <div class="stat-label">Duration</div>
                        </div>
                    </div>

                    ${suite.coverage ? `
                        <div class="coverage">
                            <h4>Coverage</h4>
                            <div>
                                Statements: ${suite.coverage.statements.toFixed(1)}%
                                <div class="coverage-bar">
                                    <div class="coverage-fill" style="width: ${suite.coverage.statements}%"></div>
                                </div>
                            </div>
                            <div>
                                Branches: ${suite.coverage.branches.toFixed(1)}%
                                <div class="coverage-bar">
                                    <div class="coverage-fill" style="width: ${suite.coverage.branches}%"></div>
                                </div>
                            </div>
                            <div>
                                Functions: ${suite.coverage.functions.toFixed(1)}%
                                <div class="coverage-bar">
                                    <div class="coverage-fill" style="width: ${suite.coverage.functions}%"></div>
                                </div>
                            </div>
                        </div>
                    ` : ''}

                    ${suite.errors.length > 0 ? `
                        <div class="errors">
                            <h4>Errors</h4>
                            ${suite.errors.map(error => `
                                <div style="background: #f8f9fa; padding: 10px; border-radius: 4px; margin: 5px 0;">
                                    <strong>${error.message}</strong>
                                    <pre style="font-size: 12px; margin: 5px 0 0 0; color: #666;">${error.stack}</pre>
                                </div>
                            `).join('')}
                        </div>
                    ` : ''}
                </div>
            </div>
        `).join('')}
    </div>
</body>
</html>`;
  }

  async generateJUnitReport() {
    const junitXml = this.createJUnitXML();
    const junitPath = path.join(this.artifactsDir, 'junit.xml');
    await fs.writeFile(junitPath, junitXml);

    console.log(`📄 JUnit Report: ${junitPath}`);
  }

  createJUnitXML() {
    const { summary, suites } = this.results;

    const testsuites = suites.map(suite => {
      const testsuite = `    <testsuite name="${this.escapeXml(suite.name)}" tests="${suite.tests.total}" failures="${suite.tests.failed}" skipped="${suite.tests.skipped}" time="${(suite.duration / 1000).toFixed(3)}">`;
      const testcases = Array(suite.tests.total).fill(0).map((_, i) => {
        const status = i < suite.tests.passed ? 'passed' : i < suite.tests.passed + suite.tests.failed ? 'failed' : 'skipped';
        return `      <testcase name="test-${i + 1}" classname="${this.escapeXml(suite.name)}" time="0">
        ${status === 'failed' ? '<failure message="Test failed">Test failed</failure>' : ''}
        ${status === 'skipped' ? '<skipped message="Test skipped">Test skipped</skipped>' : ''}
      </testcase>`;
      }).join('\n');

      return testsuite + '\n' + testcases + '\n    </testsuite>';
    }).join('\n');

    return `<?xml version="1.0" encoding="UTF-8"?>
<testsuites tests="${summary.total}" failures="${summary.failed}" time="${(summary.duration / 1000).toFixed(3)}">
${testsuites}
</testsuites>`;
  }

  escapeXml(str) {
    return str.replace(/[<>&'"]/g, char => {
      switch (char) {
        case '<': return '&lt;';
        case '>': return '&gt;';
        case '&': return '&amp;';
        case '"': return '&quot;';
        case "'": return '&#39;';
        default: return char;
      }
    });
  }

  async generatePerformanceReport() {
    const perfSuite = this.results.suites.find(s => s.performance);
    if (!perfSuite) return;

    const report = {
      timestamp: Date.now(),
      suite: perfSuite.name,
      metrics: perfSuite.performance,
      thresholds: TEST_CONFIG.performance,
      status: perfSuite.performance.warnings.length === 0 ? 'pass' : 'warn'
    };

    const reportPath = path.join(this.artifactsDir, 'performance-report.json');
    await fs.writeFile(reportPath, JSON.stringify(report, null, 2));

    console.log(`📄 Performance Report: ${reportPath}`);
  }

  async cleanup() {
    // Clean up temporary files
    try {
      const tempFiles = await fs.readdir(this.artifactsDir);
      for (const file of tempFiles) {
        if (file.startsWith('jest.') && file.endsWith('.config.js')) {
          await fs.unlink(path.join(this.artifactsDir, file));
        }
      }
    } catch (error) {
      // Ignore cleanup errors
    }
  }

  printSummary() {
    const { summary } = this.results;

    console.log('📊 TEST SUMMARY');
    console.log('================');
    console.log(`Total Tests: ${summary.total}`);
    console.log(`✅ Passed: ${summary.passed}`);
    console.log(`❌ Failed: ${summary.failed}`);
    console.log(`⏭️  Skipped: ${summary.skipped}`);
    console.log(`⏱️  Duration: ${this.formatDuration(summary.duration)}`);

    if (summary.coverage) {
      console.log('\n📈 COVERAGE');
      console.log('============');
      console.log(`Statements: ${summary.coverage.statements.toFixed(1)}%`);
      console.log(`Branches: ${summary.coverage.branches.toFixed(1)}%`);
      console.log(`Functions: ${summary.coverage.functions.toFixed(1)}%`);
      console.log(`Lines: ${summary.coverage.lines.toFixed(1)}%`);
    }

    console.log('\n🎯 SUITE BREAKDOWN');
    console.log('==================');
    this.results.suites.forEach(suite => {
      const status = suite.status === 'passed' ? '✅' :
                    suite.status === 'failed' ? '❌' :
                    suite.status === 'skipped' ? '⏭️' : '💥';

      console.log(`${status} ${suite.name}: ${suite.tests.passed}/${suite.tests.total} (${this.formatDuration(suite.duration)})`);
    });

    const overallStatus = summary.failed === 0 ? '🎉 ALL TESTS PASSED!' : '💥 SOME TESTS FAILED';
    console.log(`\n${overallStatus}`);
    console.log(`\n📁 Reports saved to: ${this.artifactsDir}`);
  }

  formatDuration(ms) {
    if (ms < 1000) return `${ms}ms`;
    if (ms < 60000) return `${(ms / 1000).toFixed(1)}s`;
    return `${Math.floor(ms / 60000)}m ${Math.floor((ms % 60000) / 1000)}s`;
  }
}

// CLI Interface
function parseArgs() {
  const args = process.argv.slice(2);
  const options = {};

  for (let i = 0; i < args.length; i++) {
    const arg = args[i];

    if (arg === '--verbose' || arg === '-v') {
      options.verbose = true;
    } else if (arg === '--coverage' || arg === '-c') {
      options.coverage = true;
    } else if (arg === '--junit' || arg === '-j') {
      options.junit = true;
    } else if (arg === '--performance' || arg === '-p') {
      options.performance = true;
    } else if (arg === '--continue-on-failure') {
      options.continueOnFailure = true;
    } else if (arg === '--artifacts-dir') {
      options.artifactsDir = args[++i];
    } else if (arg === '--help' || arg === '-h') {
      printUsage();
      process.exit(0);
    }
  }

  return options;
}

function printUsage() {
  console.log(`
Usage: node run-all-tests.js [options]

Options:
  -v, --verbose              Enable verbose output
  -c, --coverage             Generate coverage report
  -j, --junit                Generate JUnit XML report
  -p, --performance          Generate performance report
  --continue-on-failure      Continue running tests even if required suites fail
  --artifacts-dir <dir>      Directory for test artifacts (default: ./test-artifacts)
  -h, --help                 Show this help message

Environment Variables:
  VERBOSE=true              Enable verbose output
  COVERAGE=false            Disable coverage collection
  PERFORMANCE=false         Disable performance metrics
  JUNIT=true                Enable JUnit XML output
  CONTINUE_ON_FAILURE=true  Continue on suite failures
  ARTIFACTS_DIR=<dir>       Set artifacts directory

Examples:
  node run-all-tests.js --verbose --coverage
  JUNIT=true node run-all-tests.js
  node run-all-tests.js --artifacts-dir ./reports --performance
`);
}

// Apply CLI options
const cliOptions = parseArgs();

if (cliOptions.verbose) process.env.VERBOSE = 'true';
if (cliOptions.coverage) process.env.COVERAGE = 'true';
if (cliOptions.junit) process.env.JUNIT = 'true';
if (cliOptions.performance) process.env.PERFORMANCE = 'true';
if (cliOptions.continueOnFailure) process.env.CONTINUE_ON_FAILURE = 'true';
if (cliOptions.artifactsDir) process.env.ARTIFACTS_DIR = cliOptions.artifactsDir;

// Run the tests
if (require.main === module) {
  const runner = new TestRunner();
  runner.run().catch(error => {
    console.error('Fatal error:', error);
    process.exit(1);
  });
}

module.exports = TestRunner;