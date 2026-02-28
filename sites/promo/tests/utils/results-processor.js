/**
 * Jest Test Results Processor for Glossary Test Suite
 *
 * Custom processor for analyzing and enhancing test results with:
 * - Performance metrics collection
 * - Error pattern analysis
 * - Coverage quality assessment
 * - Test stability tracking
 * - Regression detection
 */

const fs = require('fs');
const path = require('path');

/**
 * Process Jest test results for enhanced reporting and analysis
 * @param {Object} results - Jest test results object
 * @returns {Object} Enhanced results object
 */
function processResults(results) {
  const startTime = Date.now();

  try {
    // Enhance results with custom metrics
    const enhancedResults = {
      ...results,
      customMetrics: {
        processingTime: 0,
        qualityScore: 0,
        stabilityIndex: 0,
        performanceGrade: 'A',
        regressionRisk: 'LOW',
        recommendations: [],
        patterns: {
          errorTypes: {},
          slowTests: [],
          flakyTests: [],
          coverageGaps: []
        }
      }
    };

    // Analyze test results
    analyzeTestPerformance(enhancedResults);
    analyzeErrorPatterns(enhancedResults);
    analyzeCoverageQuality(enhancedResults);
    calculateQualityMetrics(enhancedResults);
    generateRecommendations(enhancedResults);

    // Save enhanced results
    saveEnhancedResults(enhancedResults);

    // Calculate processing time
    enhancedResults.customMetrics.processingTime = Date.now() - startTime;

    // Log summary if verbose
    if (process.env.VERBOSE === 'true') {
      logResultsSummary(enhancedResults);
    }

    return enhancedResults;

  } catch (error) {
    console.warn('Results processor error:', error.message);
    return results; // Return original results if processing fails
  }
}

/**
 * Analyze test performance and identify slow/problematic tests
 */
function analyzeTestPerformance(results) {
  const { testResults } = results;
  const slowTests = [];
  const flakyTests = [];
  let totalTestTime = 0;

  testResults.forEach(suiteResult => {
    const { testResults: tests, perfStats } = suiteResult;

    // Track suite performance
    if (perfStats && perfStats.runtime > 30000) { // > 30 seconds
      slowTests.push({
        suite: suiteResult.testFilePath,
        runtime: perfStats.runtime,
        type: 'suite'
      });
    }

    // Analyze individual test performance
    tests.forEach(test => {
      const duration = test.duration || 0;
      totalTestTime += duration;

      // Identify slow tests (> 1 second)
      if (duration > 1000) {
        slowTests.push({
          suite: suiteResult.testFilePath,
          test: test.fullName,
          duration,
          type: 'test'
        });
      }

      // Identify potentially flaky tests (based on error patterns)
      if (test.status === 'failed' && isLikelyFlaky(test)) {
        flakyTests.push({
          suite: suiteResult.testFilePath,
          test: test.fullName,
          reason: test.failureMessages[0]
        });
      }
    });
  });

  // Calculate performance grade
  const avgTestTime = totalTestTime / Math.max(results.numTotalTests, 1);
  const performanceGrade = avgTestTime < 100 ? 'A' :
                          avgTestTime < 500 ? 'B' :
                          avgTestTime < 1000 ? 'C' : 'D';

  results.customMetrics.patterns.slowTests = slowTests;
  results.customMetrics.patterns.flakyTests = flakyTests;
  results.customMetrics.performanceGrade = performanceGrade;
  results.customMetrics.avgTestTime = avgTestTime;
}

/**
 * Check if a test failure appears to be flaky/intermittent
 */
function isLikelyFlaky(test) {
  const flakyPatterns = [
    /timeout/i,
    /race condition/i,
    /async/i,
    /timing/i,
    /intermittent/i,
    /sometimes/i,
    /occasionally/i
  ];

  const failureMessage = test.failureMessages.join(' ');
  return flakyPatterns.some(pattern => pattern.test(failureMessage));
}

/**
 * Analyze error patterns to identify common failure modes
 */
function analyzeErrorPatterns(results) {
  const errorTypes = {};
  const { testResults } = results;

  testResults.forEach(suiteResult => {
    suiteResult.testResults.forEach(test => {
      if (test.status === 'failed') {
        test.failureMessages.forEach(message => {
          const errorType = categorizeError(message);
          errorTypes[errorType] = (errorTypes[errorType] || 0) + 1;
        });
      }
    });
  });

  results.customMetrics.patterns.errorTypes = errorTypes;

  // Determine regression risk based on error patterns
  const criticalErrorCount = (errorTypes['API_ERROR'] || 0) +
                            (errorTypes['MEMORY_ERROR'] || 0) +
                            (errorTypes['SECURITY_ERROR'] || 0);

  results.customMetrics.regressionRisk = criticalErrorCount > 0 ? 'HIGH' :
                                        Object.keys(errorTypes).length > 3 ? 'MEDIUM' : 'LOW';
}

/**
 * Categorize error messages into types
 */
function categorizeError(message) {
  const message_lower = message.toLowerCase();

  if (message_lower.includes('timeout') || message_lower.includes('async')) return 'TIMING_ERROR';
  if (message_lower.includes('network') || message_lower.includes('fetch')) return 'NETWORK_ERROR';
  if (message_lower.includes('memory') || message_lower.includes('heap')) return 'MEMORY_ERROR';
  if (message_lower.includes('permission') || message_lower.includes('security')) return 'SECURITY_ERROR';
  if (message_lower.includes('dom') || message_lower.includes('element')) return 'DOM_ERROR';
  if (message_lower.includes('api') || message_lower.includes('function')) return 'API_ERROR';
  if (message_lower.includes('type') || message_lower.includes('undefined')) return 'TYPE_ERROR';
  if (message_lower.includes('assert') || message_lower.includes('expect')) return 'ASSERTION_ERROR';

  return 'UNKNOWN_ERROR';
}

/**
 * Analyze coverage quality and identify gaps
 */
function analyzeCoverageQuality(results) {
  const coverageGaps = [];

  if (results.coverageMap) {
    const coverage = results.coverageMap.getCoverageSummary();

    // Check for coverage gaps
    ['statements', 'branches', 'functions', 'lines'].forEach(type => {
      const percentage = coverage[type].pct;
      if (percentage < 95) {
        coverageGaps.push({
          type,
          percentage,
          gap: 95 - percentage,
          severity: percentage < 90 ? 'HIGH' : percentage < 95 ? 'MEDIUM' : 'LOW'
        });
      }
    });
  }

  results.customMetrics.patterns.coverageGaps = coverageGaps;
}

/**
 * Calculate overall quality metrics and scores
 */
function calculateQualityMetrics(results) {
  const {
    numTotalTests,
    numPassedTests,
    numFailedTests,
    numPendingTests
  } = results;

  // Base quality score (0-100)
  const passRate = numTotalTests > 0 ? (numPassedTests / numTotalTests) * 100 : 0;
  let qualityScore = passRate;

  // Adjust for coverage
  if (results.coverageMap) {
    const coverage = results.coverageMap.getCoverageSummary();
    const avgCoverage = ['statements', 'branches', 'functions', 'lines']
      .reduce((sum, type) => sum + coverage[type].pct, 0) / 4;
    qualityScore = (qualityScore * 0.7) + (avgCoverage * 0.3);
  }

  // Adjust for performance
  const performancePenalty = {
    'A': 0,
    'B': 5,
    'C': 15,
    'D': 25
  };
  qualityScore -= performancePenalty[results.customMetrics.performanceGrade] || 0;

  // Adjust for flaky tests
  const flakyPenalty = Math.min(results.customMetrics.patterns.flakyTests.length * 2, 10);
  qualityScore -= flakyPenalty;

  // Calculate stability index (0-1)
  const stabilityIndex = Math.max(0, Math.min(1,
    (passRate / 100) *
    (1 - (results.customMetrics.patterns.flakyTests.length / Math.max(numTotalTests, 1))) *
    (results.customMetrics.regressionRisk === 'LOW' ? 1 :
     results.customMetrics.regressionRisk === 'MEDIUM' ? 0.8 : 0.6)
  ));

  results.customMetrics.qualityScore = Math.max(0, Math.min(100, qualityScore));
  results.customMetrics.stabilityIndex = stabilityIndex;
}

/**
 * Generate actionable recommendations based on analysis
 */
function generateRecommendations(results) {
  const recommendations = [];
  const { patterns, qualityScore, performanceGrade, regressionRisk } = results.customMetrics;

  // Coverage recommendations
  patterns.coverageGaps.forEach(gap => {
    if (gap.severity === 'HIGH') {
      recommendations.push({
        type: 'COVERAGE',
        priority: 'HIGH',
        message: `Increase ${gap.type} coverage by ${gap.gap.toFixed(1)}% to meet 95% threshold`,
        action: `Add tests for uncovered ${gap.type}`
      });
    }
  });

  // Performance recommendations
  if (performanceGrade === 'C' || performanceGrade === 'D') {
    recommendations.push({
      type: 'PERFORMANCE',
      priority: 'MEDIUM',
      message: `Test performance grade is ${performanceGrade}. Consider optimization.`,
      action: 'Review and optimize slow tests, consider test parallelization'
    });
  }

  patterns.slowTests.forEach(slowTest => {
    recommendations.push({
      type: 'PERFORMANCE',
      priority: 'LOW',
      message: `Slow ${slowTest.type}: ${slowTest.test || slowTest.suite}`,
      action: `Optimize test to run under ${slowTest.type === 'test' ? '1s' : '30s'}`
    });
  });

  // Flaky test recommendations
  patterns.flakyTests.forEach(flakyTest => {
    recommendations.push({
      type: 'RELIABILITY',
      priority: 'HIGH',
      message: `Potentially flaky test: ${flakyTest.test}`,
      action: 'Investigate and fix intermittent failure causes'
    });
  });

  // Quality recommendations
  if (qualityScore < 85) {
    recommendations.push({
      type: 'QUALITY',
      priority: 'HIGH',
      message: `Overall quality score is ${qualityScore.toFixed(1)}%. Target: 90%+`,
      action: 'Focus on test coverage, performance, and reliability improvements'
    });
  }

  // Regression risk recommendations
  if (regressionRisk === 'HIGH') {
    recommendations.push({
      type: 'RISK',
      priority: 'CRITICAL',
      message: 'High regression risk detected due to critical error patterns',
      action: 'Investigate API, memory, or security errors before release'
    });
  }

  results.customMetrics.recommendations = recommendations;
}

/**
 * Save enhanced results to artifacts directory
 */
function saveEnhancedResults(results) {
  try {
    const artifactsDir = './test-artifacts';

    // Ensure directory exists
    if (!fs.existsSync(artifactsDir)) {
      fs.mkdirSync(artifactsDir, { recursive: true });
    }

    // Save enhanced results
    const resultsPath = path.join(artifactsDir, 'enhanced-results.json');
    fs.writeFileSync(resultsPath, JSON.stringify(results.customMetrics, null, 2));

    // Save recommendations separately for easy access
    const recommendationsPath = path.join(artifactsDir, 'recommendations.json');
    fs.writeFileSync(recommendationsPath, JSON.stringify(results.customMetrics.recommendations, null, 2));

  } catch (error) {
    console.warn('Could not save enhanced results:', error.message);
  }
}

/**
 * Log results summary to console
 */
function logResultsSummary(results) {
  const { customMetrics } = results;

  console.log('\n📊 TEST ANALYSIS SUMMARY');
  console.log('========================');
  console.log(`Quality Score: ${customMetrics.qualityScore.toFixed(1)}/100`);
  console.log(`Stability Index: ${(customMetrics.stabilityIndex * 100).toFixed(1)}%`);
  console.log(`Performance Grade: ${customMetrics.performanceGrade}`);
  console.log(`Regression Risk: ${customMetrics.regressionRisk}`);

  if (customMetrics.patterns.slowTests.length > 0) {
    console.log(`⚠️  Slow Tests: ${customMetrics.patterns.slowTests.length}`);
  }

  if (customMetrics.patterns.flakyTests.length > 0) {
    console.log(`🔄 Flaky Tests: ${customMetrics.patterns.flakyTests.length}`);
  }

  if (customMetrics.recommendations.length > 0) {
    console.log(`💡 Recommendations: ${customMetrics.recommendations.length}`);
    customMetrics.recommendations.slice(0, 3).forEach(rec => {
      console.log(`   ${rec.priority}: ${rec.message}`);
    });
  }

  console.log(`⏱️  Analysis Time: ${customMetrics.processingTime}ms\n`);
}

module.exports = processResults;