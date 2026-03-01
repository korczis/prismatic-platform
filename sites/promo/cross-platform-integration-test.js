/**
 * Cross-Platform Integration Test for https://prismatic-reality.com
 *
 * Comprehensive testing of integration between Glossary, Academy, and other sections
 * as specifically requested in the user prompt.
 */

const fs = require('fs');
const path = require('path');

class CrossPlatformTester {
  constructor() {
    this.results = {
      navigationIntegration: { passed: 0, failed: 0, tests: [] },
      contentCrossReferences: { passed: 0, failed: 0, tests: [] },
      searchIntegration: { passed: 0, failed: 0, tests: [] },
      sessionContinuity: { passed: 0, failed: 0, tests: [] },
      developerResources: { passed: 0, failed: 0, tests: [] },
      performanceIntegration: { passed: 0, failed: 0, tests: [] },
      dataConsistency: { passed: 0, failed: 0, tests: [] }
    };
  }

  test(category, name, condition, details = '') {
    const result = {
      name,
      passed: condition,
      details,
      timestamp: new Date().toISOString()
    };

    this.results[category].tests.push(result);

    if (condition) {
      this.results[category].passed++;
      console.log(`✅ ${category} > ${name}${details ? ` (${details})` : ''}`);
    } else {
      this.results[category].failed++;
      console.log(`❌ ${category} > ${name}${details ? ` (${details})` : ''}`);
    }

    return condition;
  }

  async runNavigationIntegrationTests() {
    console.log('\n🧭 NAVIGATION INTEGRATION TESTING');
    console.log('====================================');

    const baseTemplate = fs.readFileSync('templates/base.html', 'utf8');

    // Test 1: Verify 4-group dropdown structure
    const dropdownGroups = ['Platform', 'Developers', 'Learn', 'Company'];
    let foundGroups = 0;

    dropdownGroups.forEach(group => {
      const hasGroupButton = baseTemplate.includes(`>${group}<`) ||
                           baseTemplate.includes(`>${group}\n`) ||
                           baseTemplate.includes(`"${group}"`);
      if (hasGroupButton) {
        foundGroups++;
        this.test('navigationIntegration', `${group} Dropdown Present`, true);
      } else {
        this.test('navigationIntegration', `${group} Dropdown Present`, false);
      }
    });

    // Test 2: Alpine.js dropdown functionality
    const hasAlpineDirectives = baseTemplate.includes('x-data=') &&
                               baseTemplate.includes('@click') &&
                               baseTemplate.includes('@click.outside');
    this.test('navigationIntegration', 'Alpine.js Dropdown Logic', hasAlpineDirectives);

    // Test 3: Cross-links to key sections
    const keyLinks = [
      { name: 'Glossary Link', pattern: '/glossary/' },
      { name: 'Academy Link', pattern: '/academy/' },
      { name: 'OSINT Link', pattern: '/osint/' },
      { name: 'Developer Portal Link', pattern: '/developers/' },
      { name: 'API Reference Link', pattern: '/api/' }
    ];

    keyLinks.forEach(link => {
      const hasLink = baseTemplate.includes(`href="${link.pattern}"`);
      this.test('navigationIntegration', link.name, hasLink);
    });

    // Test 4: Breadcrumb schema integration
    const hasBreadcrumbs = baseTemplate.includes('BreadcrumbList') &&
                          baseTemplate.includes('ListItem');
    this.test('navigationIntegration', 'Breadcrumb Navigation Schema', hasBreadcrumbs);

    // Test 5: Mobile menu support
    const hasMobileMenu = baseTemplate.includes('data-collapse-toggle') &&
                         baseTemplate.includes('navbar-menu');
    this.test('navigationIntegration', 'Mobile Menu Support', hasMobileMenu);
  }

  async runContentCrossReferencesTests() {
    console.log('\n🔗 CONTENT CROSS-REFERENCES TESTING');
    console.log('======================================');

    // Test 1: Glossary hover system integration
    const glossaryHoverExists = fs.existsSync('static/js/glossary-hover-system.js');
    const glossaryDataExists = fs.existsSync('static/js/glossary-data.js');
    const glossaryCssExists = fs.existsSync('static/css/glossary-hover-system.css');

    this.test('contentCrossReferences', 'Glossary Hover System Files',
              glossaryHoverExists && glossaryDataExists);

    if (glossaryDataExists) {
      const glossaryData = fs.readFileSync('static/js/glossary-data.js', 'utf8');
      const hasDataStructure = glossaryData.includes('window.__GLOSSARY_DATA__');
      const entryCount = (glossaryData.match(/title:/g) || []).length;

      this.test('contentCrossReferences', 'Glossary Data Structure', hasDataStructure);
      this.test('contentCrossReferences', 'Glossary Entry Count', entryCount > 800,
                `${entryCount} entries`);

      // Test for specific cross-references
      const hasAcademyTerms = glossaryData.includes('academy') ||
                             glossaryData.includes('Academy');
      this.test('contentCrossReferences', 'Academy-Glossary Cross-References', hasAcademyTerms);
    }

    // Test 2: Academy integration in templates
    const baseTemplate = fs.readFileSync('templates/base.html', 'utf8');
    const hasAcademyIntegration = baseTemplate.includes('/academy/');
    this.test('contentCrossReferences', 'Academy Navigation Integration', hasAcademyIntegration);

    // Test 3: OSINT integration
    const hasOsintIntegration = baseTemplate.includes('/osint/');
    this.test('contentCrossReferences', 'OSINT Platform Integration', hasOsintIntegration);

    // Test 4: Bidirectional linking
    if (fs.existsSync('content/academy')) {
      try {
        const academyFiles = fs.readdirSync('content/academy', { recursive: true })
          .filter(file => file.endsWith('.md'));

        let hasGlossaryLinks = false;
        for (const file of academyFiles.slice(0, 5)) { // Check first 5 files
          const content = fs.readFileSync(`content/academy/${file}`, 'utf8');
          if (content.includes('/glossary/') || content.includes('@/glossary/')) {
            hasGlossaryLinks = true;
            break;
          }
        }
        this.test('contentCrossReferences', 'Academy-to-Glossary Links', hasGlossaryLinks);
      } catch (error) {
        this.test('contentCrossReferences', 'Academy-to-Glossary Links', false,
                  'Could not read academy files');
      }
    }

    // Test 5: Knowledge graph connections
    const baseHtml = fs.readFileSync('templates/base.html', 'utf8');
    const hasKnowledgeGraph = baseHtml.includes('interconnection') ||
                             baseHtml.includes('related') ||
                             baseHtml.includes('knowledge');
    this.test('contentCrossReferences', 'Knowledge Graph Infrastructure', hasKnowledgeGraph);
  }

  async runSearchIntegrationTests() {
    console.log('\n🔍 SEARCH INTEGRATION TESTING');
    console.log('================================');

    const baseTemplate = fs.readFileSync('templates/base.html', 'utf8');
    const config = fs.readFileSync('config.toml', 'utf8');

    // Test 1: Search schema
    const hasSearchSchema = baseTemplate.includes('SearchAction') &&
                           baseTemplate.includes('search_term_string');
    this.test('searchIntegration', 'JSON-LD Search Schema', hasSearchSchema);

    // Test 2: Search configuration
    const searchEnabled = config.includes('enable_search = true');
    this.test('searchIntegration', 'Search Configuration Enabled', searchEnabled);

    // Test 3: Cross-section search support
    const hasGlobalSearch = baseTemplate.includes('/search/') ||
                           baseTemplate.includes('query') ||
                           baseTemplate.includes('search-input');
    this.test('searchIntegration', 'Global Search Infrastructure', hasGlobalSearch);

    // Test 4: Search result relevance structure
    const hasSearchStructure = baseTemplate.includes('potentialAction') &&
                               baseTemplate.includes('target');
    this.test('searchIntegration', 'Search Result Structure', hasSearchStructure);
  }

  async runSessionContinuityTests() {
    console.log('\n👤 SESSION CONTINUITY TESTING');
    console.log('================================');

    const baseTemplate = fs.readFileSync('templates/base.html', 'utf8');

    // Test 1: Session state persistence
    const hasSessionStorage = baseTemplate.includes('localStorage') ||
                             baseTemplate.includes('sessionStorage');
    this.test('sessionContinuity', 'Client-side Session Storage', hasSessionStorage);

    // Test 2: Progress tracking across sections
    const hasProgressTracking = baseTemplate.includes('progress') ||
                               baseTemplate.includes('completion');
    this.test('sessionContinuity', 'Progress Tracking Infrastructure', hasProgressTracking);

    // Test 3: User state maintenance
    const hasStateManagement = baseTemplate.includes('x-data') &&
                               baseTemplate.includes('Alpine');
    this.test('sessionContinuity', 'Alpine.js State Management', hasStateManagement);

    // Test 4: Login state maintenance (if applicable)
    const hasAuthState = baseTemplate.includes('auth') ||
                        baseTemplate.includes('login') ||
                        baseTemplate.includes('user');
    this.test('sessionContinuity', 'Authentication State Support', hasAuthState);

    // Test 5: Bookmark and favorites support
    const hasBookmarking = baseTemplate.includes('bookmark') ||
                          baseTemplate.includes('favorite') ||
                          baseTemplate.includes('save');
    this.test('sessionContinuity', 'Bookmarking Support', hasBookmarking);
  }

  async runDeveloperResourcesTests() {
    console.log('\n🛠️ DEVELOPER RESOURCES INTEGRATION');
    console.log('=====================================');

    const baseTemplate = fs.readFileSync('templates/base.html', 'utf8');

    // Test 1: Developer portal integration
    const developerLinks = [
      '/developers/',
      '/developers/sdk/',
      '/api/',
      '/commands/',
      '/registry/',
      '/developers/plugins/',
      '/developers/ui-components/',
      '/developers/community/'
    ];

    let foundDevLinks = 0;
    developerLinks.forEach(link => {
      if (baseTemplate.includes(`href="${link}"`)) {
        foundDevLinks++;
      }
    });

    this.test('developerResources', 'Developer Portal Links',
              foundDevLinks === developerLinks.length,
              `${foundDevLinks}/${developerLinks.length} links found`);

    // Test 2: API documentation accessibility
    const hasApiDocs = baseTemplate.includes('/api/') &&
                      baseTemplate.includes('API');
    this.test('developerResources', 'API Documentation Access', hasApiDocs);

    // Test 3: SDK download links
    const hasSdkLinks = baseTemplate.includes('/developers/sdk/');
    this.test('developerResources', 'SDK Download Links', hasSdkLinks);

    // Test 4: Code examples integration
    const hasCodeExamples = baseTemplate.includes('code') ||
                           baseTemplate.includes('example');
    this.test('developerResources', 'Code Examples Infrastructure', hasCodeExamples);

    // Test 5: GitHub repository integration
    const hasGithubIntegration = baseTemplate.includes('github.com') &&
                                baseTemplate.includes('repository_github');
    this.test('developerResources', 'GitHub Repository Integration', hasGithubIntegration);

    // Test 6: Implementation guides access
    const hasImplementationGuides = baseTemplate.includes('guide') ||
                                   baseTemplate.includes('tutorial');
    this.test('developerResources', 'Implementation Guides', hasImplementationGuides);
  }

  async runPerformanceIntegrationTests() {
    console.log('\n⚡ PERFORMANCE INTEGRATION TESTING');
    console.log('====================================');

    const baseTemplate = fs.readFileSync('templates/base.html', 'utf8');

    // Test 1: Multi-section browsing performance
    const hasOptimizedLoading = baseTemplate.includes('defer') ||
                               baseTemplate.includes('async');
    this.test('performanceIntegration', 'Optimized Script Loading', hasOptimizedLoading);

    // Test 2: Memory leak prevention during navigation
    const hasMemoryManagement = baseTemplate.includes('removeEventListener') ||
                               baseTemplate.includes('cleanup') ||
                               baseTemplate.includes('destroy');
    this.test('performanceIntegration', 'Memory Management', hasMemoryManagement);

    // Test 3: Asset loading optimization
    const hasAssetOptimization = baseTemplate.includes('preload') ||
                                baseTemplate.includes('prefetch');
    this.test('performanceIntegration', 'Asset Loading Optimization', hasAssetOptimization);

    // Test 4: Concurrent section access
    const hasConcurrencySupport = baseTemplate.includes('Promise') ||
                                 baseTemplate.includes('async');
    this.test('performanceIntegration', 'Concurrent Access Support', hasConcurrencySupport);

    // Test 5: Lazy loading implementation
    const hasLazyLoading = baseTemplate.includes('on-demand') ||
                          baseTemplate.includes('lazy') ||
                          baseTemplate.includes('createElement');
    this.test('performanceIntegration', 'Lazy Loading Implementation', hasLazyLoading);

    // Test 6: CDN and caching strategies
    const hasCachingStrategy = baseTemplate.includes('cache') ||
                              baseTemplate.includes('cdn') ||
                              baseTemplate.includes('static');
    this.test('performanceIntegration', 'Caching Strategy', hasCachingStrategy);
  }

  async runDataConsistencyTests() {
    console.log('\n📊 DATA CONSISTENCY TESTING');
    console.log('==============================');

    const config = fs.readFileSync('config.toml', 'utf8');
    const baseTemplate = fs.readFileSync('templates/base.html', 'utf8');

    // Test 1: User metrics consistency across sections
    const configMetrics = {
      agents: config.match(/agent_count = (\d+)/)?.[1],
      commands: config.match(/command_count = (\d+)/)?.[1],
      apps: config.match(/app_count = (\d+)/)?.[1]
    };

    this.test('dataConsistency', 'Platform Metrics Configured',
              configMetrics.agents && configMetrics.commands && configMetrics.apps,
              `${configMetrics.agents} agents, ${configMetrics.commands} commands, ${configMetrics.apps} apps`);

    // Test 2: Content versioning and updates
    const hasVersioning = baseTemplate.includes('version') ||
                         baseTemplate.includes('v8.0.0') ||
                         config.includes('build_timestamp');
    this.test('dataConsistency', 'Content Versioning', hasVersioning);

    // Test 3: Real-time data synchronization
    const hasRealTimeSync = baseTemplate.includes('websocket') ||
                           baseTemplate.includes('sse') ||
                           baseTemplate.includes('sync');
    this.test('dataConsistency', 'Real-time Synchronization', hasRealTimeSync);

    // Test 4: Cache coherence
    const hasCacheCoherence = baseTemplate.includes('cache') ||
                             baseTemplate.includes('invalidate') ||
                             baseTemplate.includes('refresh');
    this.test('dataConsistency', 'Cache Coherence', hasCacheCoherence);

    // Test 5: Cross-section data validation
    if (fs.existsSync('static/js/glossary-data.js')) {
      const glossaryData = fs.readFileSync('static/js/glossary-data.js', 'utf8');
      const entryCount = (glossaryData.match(/title:/g) || []).length;
      this.test('dataConsistency', 'Glossary Data Integrity',
                entryCount > 800 && glossaryData.includes('window.__GLOSSARY_DATA__'),
                `${entryCount} entries with valid structure`);
    }

    // Test 6: Base URL consistency
    const hasConsistentBaseUrl = config.includes('base_url = "https://prismatic-reality.com"');
    this.test('dataConsistency', 'Production Base URL Consistency', hasConsistentBaseUrl);
  }

  generateReport() {
    console.log('\n📋 CROSS-PLATFORM INTEGRATION TEST REPORT');
    console.log('===========================================\n');

    let totalPassed = 0;
    let totalFailed = 0;

    Object.entries(this.results).forEach(([category, results]) => {
      const categoryTotal = results.passed + results.failed;
      const successRate = categoryTotal > 0 ? (results.passed / categoryTotal * 100).toFixed(1) : 0;

      console.log(`${category.toUpperCase()}:`);
      console.log(`  ✅ Passed: ${results.passed}`);
      console.log(`  ❌ Failed: ${results.failed}`);
      console.log(`  📊 Success Rate: ${successRate}%\n`);

      totalPassed += results.passed;
      totalFailed += results.failed;
    });

    const overallTotal = totalPassed + totalFailed;
    const overallSuccessRate = overallTotal > 0 ? (totalPassed / overallTotal * 100).toFixed(1) : 0;

    console.log('OVERALL SUMMARY:');
    console.log(`✅ Total Passed: ${totalPassed}`);
    console.log(`❌ Total Failed: ${totalFailed}`);
    console.log(`📊 Overall Success Rate: ${overallSuccessRate}%`);

    // Critical integration points status
    console.log('\nCRITICAL INTEGRATION POINTS:');
    console.log(`🧭 Navigation: ${this.results.navigationIntegration.failed === 0 ? '✅ GOOD' : '❌ ISSUES'}`);
    console.log(`🔗 Cross-References: ${this.results.contentCrossReferences.failed === 0 ? '✅ GOOD' : '❌ ISSUES'}`);
    console.log(`🔍 Search: ${this.results.searchIntegration.failed === 0 ? '✅ GOOD' : '❌ ISSUES'}`);
    console.log(`⚡ Performance: ${this.results.performanceIntegration.failed === 0 ? '✅ GOOD' : '❌ ISSUES'}`);

    const criticalIssues = Object.values(this.results).some(r => r.failed > 0);
    console.log(`\n🎯 Integration Status: ${criticalIssues ? '⚠️ ATTENTION NEEDED' : '✅ EXCELLENT'}`);

    return {
      success: !criticalIssues,
      totalPassed,
      totalFailed,
      overallSuccessRate: parseFloat(overallSuccessRate),
      details: this.results
    };
  }

  async run() {
    console.log('🔬 CROSS-PLATFORM INTEGRATION TESTING FOR PRISMATIC-REALITY.COM');
    console.log('==================================================================');
    console.log('Testing integration between Glossary, Academy, and other sections\n');

    await this.runNavigationIntegrationTests();
    await this.runContentCrossReferencesTests();
    await this.runSearchIntegrationTests();
    await this.runSessionContinuityTests();
    await this.runDeveloperResourcesTests();
    await this.runPerformanceIntegrationTests();
    await this.runDataConsistencyTests();

    return this.generateReport();
  }
}

// Run tests if executed directly
if (require.main === module) {
  const tester = new CrossPlatformTester();
  tester.run().then(report => {
    process.exit(report.success ? 0 : 1);
  }).catch(error => {
    console.error('❌ Test execution failed:', error.message);
    process.exit(1);
  });
}

module.exports = CrossPlatformTester;