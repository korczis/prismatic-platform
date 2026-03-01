/**
 * Comprehensive Cross-Platform Integration Test Suite
 *
 * Tests integration between Glossary, Academy, and other platform sections
 * of https://prismatic-reality.com as requested.
 */

const fs = require('fs');
const path = require('path');

class IntegrationTester {
  constructor() {
    this.errors = [];
    this.warnings = [];
    this.successes = [];
  }

  log(type, test, message, details = {}) {
    const logEntry = { test, message, details, timestamp: new Date().toISOString() };

    switch(type) {
      case 'error':
        this.errors.push(logEntry);
        console.error(`❌ ${test}: ${message}`);
        break;
      case 'warning':
        this.warnings.push(logEntry);
        console.warn(`⚠️  ${test}: ${message}`);
        break;
      case 'success':
        this.successes.push(logEntry);
        console.log(`✅ ${test}: ${message}`);
        break;
    }
  }

  // 1. Navigation Integration Testing
  testNavigationIntegration() {
    console.log('\n🧭 Testing Navigation Integration...');

    // Check if base.html has the 4-group dropdown structure
    try {
      const baseTemplate = fs.readFileSync('templates/base.html', 'utf8');

      // Test for 4 dropdown groups
      const dropdownGroups = ['Platform', 'Developers', 'Learn', 'Company'];
      let foundGroups = 0;

      dropdownGroups.forEach(group => {
        if (baseTemplate.includes(`>${group}</`) || baseTemplate.includes(`"${group}"`)) {
          foundGroups++;
        }
      });

      if (foundGroups === 4) {
        this.log('success', 'Navigation Structure', 'All 4 dropdown groups found in navbar');
      } else {
        this.log('error', 'Navigation Structure', `Only found ${foundGroups}/4 dropdown groups`);
      }

      // Check for Alpine.js integration
      if (baseTemplate.includes('x-data=') && baseTemplate.includes('@click')) {
        this.log('success', 'Alpine.js Integration', 'Alpine.js directives found in navigation');
      } else {
        this.log('error', 'Alpine.js Integration', 'Alpine.js directives missing from navigation');
      }

      // Check for breadcrumb support
      if (baseTemplate.includes('BreadcrumbList') && baseTemplate.includes('ListItem')) {
        this.log('success', 'Breadcrumb Integration', 'JSON-LD breadcrumbs implemented');
      } else {
        this.log('warning', 'Breadcrumb Integration', 'JSON-LD breadcrumbs missing');
      }

    } catch (error) {
      this.log('error', 'Navigation Integration', `Failed to read base template: ${error.message}`);
    }
  }

  // 2. Content Cross-References Testing
  testContentCrossReferences() {
    console.log('\n🔗 Testing Content Cross-References...');

    try {
      // Check glossary hover system
      const glossaryHoverExists = fs.existsSync('static/js/glossary-hover-system.js');
      const glossaryDataExists = fs.existsSync('static/js/glossary-data.js');

      if (glossaryHoverExists && glossaryDataExists) {
        this.log('success', 'Glossary System', 'Hover system and data files present');

        // Check glossary data structure
        const glossaryData = fs.readFileSync('static/js/glossary-data.js', 'utf8');
        if (glossaryData.includes('window.__GLOSSARY_DATA__')) {
          const entryCount = (glossaryData.match(/title:/g) || []).length;
          this.log('success', 'Glossary Data', `${entryCount} glossary entries found`);
        } else {
          this.log('error', 'Glossary Data', 'Glossary data structure invalid');
        }
      } else {
        this.log('error', 'Glossary System', 'Missing glossary hover system files');
      }

      // Check for Academy integration mentions
      const baseTemplate = fs.readFileSync('templates/base.html', 'utf8');
      if (baseTemplate.includes('/academy/')) {
        this.log('success', 'Academy Integration', 'Academy links found in navigation');
      } else {
        this.log('warning', 'Academy Integration', 'Academy links not found in main navigation');
      }

    } catch (error) {
      this.log('error', 'Content Cross-References', `Test failed: ${error.message}`);
    }
  }

  // 3. Search Integration Testing
  testSearchIntegration() {
    console.log('\n🔍 Testing Search Integration...');

    try {
      const baseTemplate = fs.readFileSync('templates/base.html', 'utf8');

      // Check for search schema
      if (baseTemplate.includes('SearchAction')) {
        this.log('success', 'Search Schema', 'JSON-LD search schema present');
      } else {
        this.log('warning', 'Search Schema', 'Search schema not found');
      }

      // Check for search configuration
      const configFile = fs.readFileSync('config.toml', 'utf8');
      if (configFile.includes('enable_search = true')) {
        this.log('success', 'Search Configuration', 'Search enabled in config');
      } else {
        this.log('warning', 'Search Configuration', 'Search not enabled in config');
      }

    } catch (error) {
      this.log('error', 'Search Integration', `Test failed: ${error.message}`);
    }
  }

  // 4. User Session Continuity Testing
  testSessionContinuity() {
    console.log('\n👤 Testing User Session Continuity...');

    try {
      const baseTemplate = fs.readFileSync('templates/base.html', 'utf8');

      // Check for session tracking mechanisms
      if (baseTemplate.includes('localStorage') || baseTemplate.includes('sessionStorage')) {
        this.log('success', 'Session Storage', 'Client-side storage mechanisms found');
      } else {
        this.log('warning', 'Session Storage', 'No client-side session storage detected');
      }

      // Check for progress tracking infrastructure
      if (baseTemplate.includes('progress') || baseTemplate.includes('state')) {
        this.log('success', 'Progress Tracking', 'Progress tracking infrastructure present');
      } else {
        this.log('warning', 'Progress Tracking', 'Progress tracking not detected');
      }

    } catch (error) {
      this.log('error', 'Session Continuity', `Test failed: ${error.message}`);
    }
  }

  // 5. Developer Resources Integration Testing
  testDeveloperResourcesIntegration() {
    console.log('\n🛠️ Testing Developer Resources Integration...');

    try {
      const baseTemplate = fs.readFileSync('templates/base.html', 'utf8');

      // Check for developer portal links
      const developerLinks = ['/developers/', '/api/', '/developers/sdk/', '/commands/', '/registry/'];
      let foundLinks = 0;

      developerLinks.forEach(link => {
        if (baseTemplate.includes(`href="${link}"`)) {
          foundLinks++;
        }
      });

      if (foundLinks === developerLinks.length) {
        this.log('success', 'Developer Links', 'All developer resource links present');
      } else {
        this.log('warning', 'Developer Links', `${foundLinks}/${developerLinks.length} developer links found`);
      }

      // Check for GitHub integration
      if (baseTemplate.includes('github.com') && baseTemplate.includes('repository_github')) {
        this.log('success', 'GitHub Integration', 'GitHub repository links integrated');
      } else {
        this.log('warning', 'GitHub Integration', 'GitHub integration incomplete');
      }

    } catch (error) {
      this.log('error', 'Developer Resources', `Test failed: ${error.message}`);
    }
  }

  // 6. Performance Integration Testing
  testPerformanceIntegration() {
    console.log('\n⚡ Testing Performance Integration...');

    try {
      const baseTemplate = fs.readFileSync('templates/base.html', 'utf8');

      // Check for performance optimizations
      const hasDefer = baseTemplate.includes('defer');
      const hasAsync = baseTemplate.includes('async');
      const hasPreload = baseTemplate.includes('preload');

      if (hasDefer || hasAsync) {
        this.log('success', 'Script Loading', 'Optimized script loading detected');
      } else {
        this.log('warning', 'Script Loading', 'No async/defer script loading optimization');
      }

      // Check for CSS optimization
      const cssFiles = ['tailwind.css', 'flowbite.min.css'];
      let cssOptimized = true;

      cssFiles.forEach(file => {
        if (!baseTemplate.includes(file)) {
          cssOptimized = false;
        }
      });

      if (cssOptimized) {
        this.log('success', 'CSS Loading', 'CSS files properly loaded');
      } else {
        this.log('error', 'CSS Loading', 'Missing required CSS files');
      }

      // Check for on-demand loading
      if (baseTemplate.includes('on-demand') || baseTemplate.includes('lazy')) {
        this.log('success', 'On-demand Loading', 'Lazy loading mechanisms detected');
      } else {
        this.log('warning', 'On-demand Loading', 'No lazy loading optimization detected');
      }

    } catch (error) {
      this.log('error', 'Performance Integration', `Test failed: ${error.message}`);
    }
  }

  // 7. Data Consistency Testing
  testDataConsistency() {
    console.log('\n📊 Testing Data Consistency...');

    try {
      // Check config consistency
      const config = fs.readFileSync('config.toml', 'utf8');
      const versionMatch = config.match(/agent_count = (\d+)/);

      if (versionMatch) {
        const agentCount = parseInt(versionMatch[1]);
        if (agentCount > 500) {
          this.log('success', 'Platform Metrics', `Agent count: ${agentCount} (healthy)`);
        } else {
          this.log('warning', 'Platform Metrics', `Agent count: ${agentCount} (may be outdated)`);
        }
      } else {
        this.log('error', 'Platform Metrics', 'Agent count not found in config');
      }

      // Check for version consistency
      if (config.includes('base_url = "https://prismatic-reality.com"')) {
        this.log('success', 'Base URL', 'Production base URL configured');
      } else {
        this.log('warning', 'Base URL', 'Base URL not set to production domain');
      }

      // Check glossary data consistency
      if (fs.existsSync('static/js/glossary-data.js')) {
        const glossaryData = fs.readFileSync('static/js/glossary-data.js', 'utf8');
        const entryCount = (glossaryData.match(/title:/g) || []).length;

        if (entryCount > 800) {
          this.log('success', 'Glossary Consistency', `${entryCount} entries (comprehensive)`);
        } else {
          this.log('warning', 'Glossary Consistency', `${entryCount} entries (may need updates)`);
        }
      }

    } catch (error) {
      this.log('error', 'Data Consistency', `Test failed: ${error.message}`);
    }
  }

  // File Structure Validation
  testFileStructure() {
    console.log('\n📁 Testing File Structure...');

    const criticalFiles = [
      'templates/base.html',
      'static/js/glossary-hover-system.js',
      'static/js/glossary-data.js',
      'static/css/tailwind.css',
      'config.toml'
    ];

    criticalFiles.forEach(file => {
      if (fs.existsSync(file)) {
        this.log('success', 'File Structure', `${file} exists`);
      } else {
        this.log('error', 'File Structure', `${file} missing`);
      }
    });
  }

  // Content Directory Analysis
  testContentStructure() {
    console.log('\n📚 Testing Content Structure...');

    try {
      const contentDir = 'content';
      if (fs.existsSync(contentDir)) {
        const sections = fs.readdirSync(contentDir, { withFileTypes: true })
          .filter(dirent => dirent.isDirectory())
          .map(dirent => dirent.name);

        const expectedSections = ['academy', 'glossary', 'agents', 'osint', 'developers'];
        let foundSections = 0;

        expectedSections.forEach(section => {
          if (sections.includes(section)) {
            foundSections++;
            this.log('success', 'Content Sections', `${section} directory found`);
          } else {
            this.log('warning', 'Content Sections', `${section} directory missing`);
          }
        });

        this.log('success', 'Content Structure', `${sections.length} total content sections`);
      } else {
        this.log('error', 'Content Structure', 'Content directory not found');
      }
    } catch (error) {
      this.log('error', 'Content Structure', `Test failed: ${error.message}`);
    }
  }

  // Run all tests
  async runAllTests() {
    console.log('🔬 CROSS-PLATFORM INTEGRATION TESTING');
    console.log('=====================================\n');

    this.testFileStructure();
    this.testNavigationIntegration();
    this.testContentCrossReferences();
    this.testSearchIntegration();
    this.testSessionContinuity();
    this.testDeveloperResourcesIntegration();
    this.testPerformanceIntegration();
    this.testDataConsistency();
    this.testContentStructure();

    // Summary Report
    console.log('\n📋 INTEGRATION TEST SUMMARY');
    console.log('============================');
    console.log(`✅ Successes: ${this.successes.length}`);
    console.log(`⚠️  Warnings: ${this.warnings.length}`);
    console.log(`❌ Errors: ${this.errors.length}`);

    if (this.errors.length > 0) {
      console.log('\n❌ CRITICAL ISSUES:');
      this.errors.forEach(error => {
        console.log(`   • ${error.test}: ${error.message}`);
      });
    }

    if (this.warnings.length > 0) {
      console.log('\n⚠️  WARNINGS:');
      this.warnings.forEach(warning => {
        console.log(`   • ${warning.test}: ${warning.message}`);
      });
    }

    const overallSuccess = this.errors.length === 0;
    console.log(`\n🎯 Overall Status: ${overallSuccess ? '✅ PASSED' : '❌ FAILED'}`);

    return {
      success: overallSuccess,
      summary: {
        successes: this.successes.length,
        warnings: this.warnings.length,
        errors: this.errors.length
      },
      details: {
        errors: this.errors,
        warnings: this.warnings,
        successes: this.successes
      }
    };
  }
}

// Run the integration tests if this file is executed directly
if (require.main === module) {
  const tester = new IntegrationTester();
  tester.runAllTests().then(result => {
    process.exit(result.success ? 0 : 1);
  });
}

module.exports = IntegrationTester;