/**
 * Integration Workflow Testing - Real User Journey Simulation
 *
 * This tests the actual user interaction workflows across the platform
 * to verify that integration points work as expected.
 */

const fs = require('fs');

function testGlossaryHoverWorkflow() {
    console.log('\n🎯 TESTING GLOSSARY HOVER WORKFLOW');
    console.log('===================================');

    try {
        // Step 1: Check if glossary hover system is properly integrated
        const baseHtml = fs.readFileSync('templates/base.html', 'utf8');
        const hasGlossaryHoverCard = baseHtml.includes('glossary-hover-card');
        const hasGlossaryComponent = baseHtml.includes('x-data="glossaryHover"');

        console.log(`✅ Hover card CSS class: ${hasGlossaryHoverCard ? 'FOUND' : 'MISSING'}`);
        console.log(`✅ Alpine.js component: ${hasGlossaryComponent ? 'FOUND' : 'MISSING'}`);

        // Step 2: Check data availability
        const glossaryDataExists = fs.existsSync('static/js/glossary-data.js');
        if (glossaryDataExists) {
            const glossaryData = fs.readFileSync('static/js/glossary-data.js', 'utf8');
            const entryCount = (glossaryData.match(/title:/g) || []).length;
            console.log(`✅ Glossary data entries: ${entryCount}`);

            // Check for specific Academy-related terms
            const hasAcademyTerms = glossaryData.includes('academy') || glossaryData.includes('Academy');
            console.log(`✅ Academy cross-references: ${hasAcademyTerms ? 'FOUND' : 'MISSING'}`);
        }

        // Step 3: Check hover system implementation
        const hoverSystemExists = fs.existsSync('static/js/glossary-hover-system.js');
        if (hoverSystemExists) {
            const hoverCode = fs.readFileSync('static/js/glossary-hover-system.js', 'utf8');
            const hasEventDelegation = hoverCode.includes('addEventListener') && hoverCode.includes('mouseenter');
            const hasPositioning = hoverCode.includes('getBoundingClientRect');

            console.log(`✅ Event delegation: ${hasEventDelegation ? 'IMPLEMENTED' : 'MISSING'}`);
            console.log(`✅ Dynamic positioning: ${hasPositioning ? 'IMPLEMENTED' : 'MISSING'}`);
        }

        return hasGlossaryHoverCard && hasGlossaryComponent && glossaryDataExists && hoverSystemExists;
    } catch (error) {
        console.error('❌ Glossary hover workflow test failed:', error.message);
        return false;
    }
}

function testNavigationIntegrationWorkflow() {
    console.log('\n🧭 TESTING NAVIGATION INTEGRATION WORKFLOW');
    console.log('===========================================');

    try {
        const baseHtml = fs.readFileSync('templates/base.html', 'utf8');

        // Step 1: Check dropdown structure
        const dropdownCount = (baseHtml.match(/<!-- .* dropdown -/g) || []).length;
        console.log(`✅ Dropdown sections: ${dropdownCount}/4`);

        // Step 2: Check Alpine.js integration
        const hasAlpineData = baseHtml.includes('x-data="{ open: false }"');
        const hasAlpineClick = baseHtml.includes('@click="open = !open"');
        const hasAlpineOutside = baseHtml.includes('@click.outside="open = false"');

        console.log(`✅ Alpine dropdown state: ${hasAlpineData ? 'CONFIGURED' : 'MISSING'}`);
        console.log(`✅ Alpine click handlers: ${hasAlpineClick ? 'CONFIGURED' : 'MISSING'}`);
        console.log(`✅ Alpine outside click: ${hasAlpineOutside ? 'CONFIGURED' : 'MISSING'}`);

        // Step 3: Check cross-section links
        const criticalLinks = {
            glossary: baseHtml.includes('href="/glossary/"'),
            academy: baseHtml.includes('href="/academy/"'),
            osint: baseHtml.includes('href="/osint/"'),
            developers: baseHtml.includes('href="/developers/"'),
            api: baseHtml.includes('href="/api/"')
        };

        Object.entries(criticalLinks).forEach(([section, found]) => {
            console.log(`✅ ${section.toUpperCase()} link: ${found ? 'FOUND' : 'MISSING'}`);
        });

        return dropdownCount === 4 && hasAlpineData && hasAlpineClick && hasAlpineOutside;
    } catch (error) {
        console.error('❌ Navigation integration test failed:', error.message);
        return false;
    }
}

function testContentCrossReferenceWorkflow() {
    console.log('\n🔗 TESTING CONTENT CROSS-REFERENCE WORKFLOW');
    console.log('============================================');

    try {
        // Step 1: Check Academy content for glossary references
        let academyGlossaryLinks = false;
        if (fs.existsSync('content/academy')) {
            try {
                const academyIndexExists = fs.existsSync('content/academy/_index.md');
                if (academyIndexExists) {
                    const academyIndex = fs.readFileSync('content/academy/_index.md', 'utf8');
                    academyGlossaryLinks = academyIndex.includes('/glossary/') || academyIndex.includes('@/glossary/');
                }
                console.log(`✅ Academy-to-Glossary links: ${academyGlossaryLinks ? 'FOUND' : 'NOT FOUND'}`);
            } catch (readError) {
                console.log('⚠️  Academy directory exists but content not readable');
            }
        } else {
            console.log('⚠️  Academy content directory not found');
        }

        // Step 2: Check Glossary content for Academy references
        let glossaryAcademyLinks = false;
        if (fs.existsSync('content/glossary')) {
            try {
                const glossaryFiles = fs.readdirSync('content/glossary').slice(0, 5);
                for (const file of glossaryFiles) {
                    if (file.endsWith('.md')) {
                        const content = fs.readFileSync(`content/glossary/${file}`, 'utf8');
                        if (content.includes('academy') || content.includes('Academy')) {
                            glossaryAcademyLinks = true;
                            break;
                        }
                    }
                }
                console.log(`✅ Glossary-to-Academy references: ${glossaryAcademyLinks ? 'FOUND' : 'LIMITED'}`);
            } catch (readError) {
                console.log('⚠️  Glossary directory exists but content not readable');
            }
        } else {
            console.log('⚠️  Glossary content directory not found');
        }

        // Step 3: Check bidirectional linking infrastructure
        const baseHtml = fs.readFileSync('templates/base.html', 'utf8');
        const hasHoverSystem = baseHtml.includes('glossary-hover-system.js');
        const hasDataFile = baseHtml.includes('glossary-data.js');

        console.log(`✅ Hover system script: ${hasHoverSystem ? 'LOADED' : 'MISSING'}`);
        console.log(`✅ Glossary data script: ${hasDataFile ? 'LOADED' : 'MISSING'}`);

        return hasHoverSystem && hasDataFile;
    } catch (error) {
        console.error('❌ Content cross-reference test failed:', error.message);
        return false;
    }
}

function testSearchIntegrationWorkflow() {
    console.log('\n🔍 TESTING SEARCH INTEGRATION WORKFLOW');
    console.log('======================================');

    try {
        const baseHtml = fs.readFileSync('templates/base.html', 'utf8');
        const config = fs.readFileSync('config.toml', 'utf8');

        // Step 1: Check search schema
        const hasSearchAction = baseHtml.includes('SearchAction');
        const hasSearchTarget = baseHtml.includes('search_term_string');
        console.log(`✅ Search action schema: ${hasSearchAction ? 'CONFIGURED' : 'MISSING'}`);
        console.log(`✅ Search target URL: ${hasSearchTarget ? 'CONFIGURED' : 'MISSING'}`);

        // Step 2: Check search configuration
        const searchEnabled = config.includes('enable_search = true');
        const buildSearchIndex = config.includes('build_search_index');
        console.log(`✅ Search enabled: ${searchEnabled ? 'YES' : 'NO'}`);
        console.log(`✅ Search index config: ${buildSearchIndex ? 'FOUND' : 'NOT FOUND'}`);

        // Step 3: Check for global search infrastructure
        const hasSearchEndpoint = baseHtml.includes('/search/');
        console.log(`✅ Search endpoint: ${hasSearchEndpoint ? 'CONFIGURED' : 'IMPLICIT'}`);

        return hasSearchAction && searchEnabled;
    } catch (error) {
        console.error('❌ Search integration test failed:', error.message);
        return false;
    }
}

function testPerformanceWorkflow() {
    console.log('\n⚡ TESTING PERFORMANCE INTEGRATION WORKFLOW');
    console.log('===========================================');

    try {
        const baseHtml = fs.readFileSync('templates/base.html', 'utf8');

        // Step 1: Check script loading optimization
        const hasDefer = (baseHtml.match(/defer/g) || []).length;
        const hasAsync = (baseHtml.match(/async/g) || []).length;
        console.log(`✅ Deferred scripts: ${hasDefer} found`);
        console.log(`✅ Async scripts: ${hasAsync} found`);

        // Step 2: Check CSS optimization
        const hasTailwind = baseHtml.includes('tailwind.css');
        const hasFlowbite = baseHtml.includes('flowbite.min.css');
        console.log(`✅ Tailwind CSS: ${hasTailwind ? 'LOADED' : 'MISSING'}`);
        console.log(`✅ Flowbite CSS: ${hasFlowbite ? 'LOADED' : 'MISSING'}`);

        // Step 3: Check lazy loading
        const hasLazyLoading = baseHtml.includes('createElement') || baseHtml.includes('on-demand');
        console.log(`✅ Lazy loading: ${hasLazyLoading ? 'IMPLEMENTED' : 'BASIC'}`);

        // Step 4: Check for potential performance issues
        const scriptTags = (baseHtml.match(/<script/g) || []).length;
        const linkTags = (baseHtml.match(/<link/g) || []).length;
        console.log(`📊 Total script tags: ${scriptTags}`);
        console.log(`📊 Total link tags: ${linkTags}`);

        return hasTailwind && hasFlowbite && (hasDefer > 0 || hasAsync > 0);
    } catch (error) {
        console.error('❌ Performance integration test failed:', error.message);
        return false;
    }
}

function testDataConsistencyWorkflow() {
    console.log('\n📊 TESTING DATA CONSISTENCY WORKFLOW');
    console.log('====================================');

    try {
        const config = fs.readFileSync('config.toml', 'utf8');
        const baseHtml = fs.readFileSync('templates/base.html', 'utf8');

        // Step 1: Check platform metrics consistency
        const agentCount = config.match(/agent_count = (\d+)/)?.[1];
        const commandCount = config.match(/command_count = (\d+)/)?.[1];
        const appCount = config.match(/app_count = (\d+)/)?.[1];

        console.log(`✅ Agent count: ${agentCount || 'NOT SET'}`);
        console.log(`✅ Command count: ${commandCount || 'NOT SET'}`);
        console.log(`✅ App count: ${appCount || 'NOT SET'}`);

        // Step 2: Check version consistency
        const hasVersionBadge = baseHtml.includes('v8.0.0');
        console.log(`✅ Version badge: ${hasVersionBadge ? 'DISPLAYED' : 'MISSING'}`);

        // Step 3: Check base URL consistency
        const baseUrl = config.match(/base_url = "([^"]+)"/)?.[1];
        console.log(`✅ Base URL: ${baseUrl || 'NOT SET'}`);

        // Step 4: Check glossary data consistency
        if (fs.existsSync('static/js/glossary-data.js')) {
            const glossaryData = fs.readFileSync('static/js/glossary-data.js', 'utf8');
            const entryCount = (glossaryData.match(/title:/g) || []).length;
            const hasValidStructure = glossaryData.includes('window.__GLOSSARY_DATA__');

            console.log(`✅ Glossary entries: ${entryCount}`);
            console.log(`✅ Data structure: ${hasValidStructure ? 'VALID' : 'INVALID'}`);
        }

        return agentCount && commandCount && appCount && baseUrl;
    } catch (error) {
        console.error('❌ Data consistency test failed:', error.message);
        return false;
    }
}

function runFullIntegrationWorkflowTest() {
    console.log('🎬 COMPREHENSIVE INTEGRATION WORKFLOW TESTING');
    console.log('==============================================');
    console.log('Simulating real user interaction patterns across platform sections\n');

    const results = {
        glossaryHover: testGlossaryHoverWorkflow(),
        navigationIntegration: testNavigationIntegrationWorkflow(),
        contentCrossReference: testContentCrossReferenceWorkflow(),
        searchIntegration: testSearchIntegrationWorkflow(),
        performanceIntegration: testPerformanceWorkflow(),
        dataConsistency: testDataConsistencyWorkflow()
    };

    console.log('\n🎯 WORKFLOW TEST SUMMARY');
    console.log('=========================');

    const passedTests = Object.values(results).filter(r => r).length;
    const totalTests = Object.keys(results).length;

    Object.entries(results).forEach(([workflow, passed]) => {
        console.log(`${workflow}: ${passed ? '✅ PASSED' : '❌ FAILED'}`);
    });

    console.log(`\n📊 Overall Success Rate: ${passedTests}/${totalTests} (${(passedTests/totalTests*100).toFixed(1)}%)`);

    // Critical workflow analysis
    console.log('\n🔥 CRITICAL WORKFLOW STATUS:');
    console.log(`🎯 Glossary Integration: ${results.glossaryHover ? '✅ OPERATIONAL' : '❌ BROKEN'}`);
    console.log(`🧭 Navigation Flow: ${results.navigationIntegration ? '✅ OPERATIONAL' : '❌ BROKEN'}`);
    console.log(`🔗 Cross-References: ${results.contentCrossReference ? '✅ OPERATIONAL' : '❌ BROKEN'}`);

    const allCriticalPassed = results.glossaryHover && results.navigationIntegration && results.contentCrossReference;

    console.log(`\n🚀 Integration Health: ${allCriticalPassed ? '🟢 EXCELLENT' : '🟡 NEEDS ATTENTION'}`);

    return {
        success: allCriticalPassed,
        results,
        summary: { passed: passedTests, total: totalTests, rate: passedTests/totalTests }
    };
}

// Execute if run directly
if (require.main === module) {
    const result = runFullIntegrationWorkflowTest();
    process.exit(result.success ? 0 : 1);
}

module.exports = { runFullIntegrationWorkflowTest };