/**
 * Integration Workflow Testing - Real User Journey Simulation
 *
 * This tests the actual user interaction workflows across the platform
 * to verify that integration points work as expected.
 */

const fs = require('fs');

function testGlossaryHoverWorkflow() {

    try {
        // Step 1: Check if glossary hover system is properly integrated
        const baseHtml = fs.readFileSync('templates/base.html', 'utf8');
        const hasGlossaryHoverCard = baseHtml.includes('glossary-hover-card');
        const hasGlossaryComponent = baseHtml.includes('x-data="glossaryHover"');


        // Step 2: Check data availability
        const glossaryDataExists = fs.existsSync('static/js/glossary-data.js');
        if (glossaryDataExists) {
            const glossaryData = fs.readFileSync('static/js/glossary-data.js', 'utf8');
            const entryCount = (glossaryData.match(/title:/g) || []).length;

            // Check for specific Academy-related terms
            const hasAcademyTerms = glossaryData.includes('academy') || glossaryData.includes('Academy');
        }

        // Step 3: Check hover system implementation
        const hoverSystemExists = fs.existsSync('static/js/glossary-hover-system.js');
        if (hoverSystemExists) {
            const hoverCode = fs.readFileSync('static/js/glossary-hover-system.js', 'utf8');
            const hasEventDelegation = hoverCode.includes('addEventListener') && hoverCode.includes('mouseenter');
            const hasPositioning = hoverCode.includes('getBoundingClientRect');

        }

        return hasGlossaryHoverCard && hasGlossaryComponent && glossaryDataExists && hoverSystemExists;
    } catch (error) {
        return false;
    }
}

function testNavigationIntegrationWorkflow() {

    try {
        const baseHtml = fs.readFileSync('templates/base.html', 'utf8');

        // Step 1: Check dropdown structure
        const dropdownCount = (baseHtml.match(/<!-- .* dropdown -/g) || []).length;

        // Step 2: Check Alpine.js integration
        const hasAlpineData = baseHtml.includes('x-data="{ open: false }"');
        const hasAlpineClick = baseHtml.includes('@click="open = !open"');
        const hasAlpineOutside = baseHtml.includes('@click.outside="open = false"');


        // Step 3: Check cross-section links
        const criticalLinks = {
            glossary: baseHtml.includes('href="/glossary/"'),
            academy: baseHtml.includes('href="/academy/"'),
            osint: baseHtml.includes('href="/osint/"'),
            developers: baseHtml.includes('href="/developers/"'),
            api: baseHtml.includes('href="/api/"')
        };

        Object.entries(criticalLinks).forEach(([section, found]) => {
        });

        return dropdownCount === 4 && hasAlpineData && hasAlpineClick && hasAlpineOutside;
    } catch (error) {
        return false;
    }
}

function testContentCrossReferenceWorkflow() {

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
            } catch (readError) {
            }
        } else {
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
            } catch (readError) {
            }
        } else {
        }

        // Step 3: Check bidirectional linking infrastructure
        const baseHtml = fs.readFileSync('templates/base.html', 'utf8');
        const hasHoverSystem = baseHtml.includes('glossary-hover-system.js');
        const hasDataFile = baseHtml.includes('glossary-data.js');


        return hasHoverSystem && hasDataFile;
    } catch (error) {
        return false;
    }
}

function testSearchIntegrationWorkflow() {

    try {
        const baseHtml = fs.readFileSync('templates/base.html', 'utf8');
        const config = fs.readFileSync('config.toml', 'utf8');

        // Step 1: Check search schema
        const hasSearchAction = baseHtml.includes('SearchAction');
        const hasSearchTarget = baseHtml.includes('search_term_string');

        // Step 2: Check search configuration
        const searchEnabled = config.includes('enable_search = true');
        const buildSearchIndex = config.includes('build_search_index');

        // Step 3: Check for global search infrastructure
        const hasSearchEndpoint = baseHtml.includes('/search/');

        return hasSearchAction && searchEnabled;
    } catch (error) {
        return false;
    }
}

function testPerformanceWorkflow() {

    try {
        const baseHtml = fs.readFileSync('templates/base.html', 'utf8');

        // Step 1: Check script loading optimization
        const hasDefer = (baseHtml.match(/defer/g) || []).length;
        const hasAsync = (baseHtml.match(/async/g) || []).length;

        // Step 2: Check CSS optimization
        const hasTailwind = baseHtml.includes('tailwind.css');
        const hasFlowbite = baseHtml.includes('flowbite.min.css');

        // Step 3: Check lazy loading
        const hasLazyLoading = baseHtml.includes('createElement') || baseHtml.includes('on-demand');

        // Step 4: Check for potential performance issues
        const scriptTags = (baseHtml.match(/<script/g) || []).length;
        const linkTags = (baseHtml.match(/<link/g) || []).length;

        return hasTailwind && hasFlowbite && (hasDefer > 0 || hasAsync > 0);
    } catch (error) {
        return false;
    }
}

function testDataConsistencyWorkflow() {

    try {
        const config = fs.readFileSync('config.toml', 'utf8');
        const baseHtml = fs.readFileSync('templates/base.html', 'utf8');

        // Step 1: Check platform metrics consistency
        const agentCount = config.match(/agent_count = (\d+)/)?.[1];
        const commandCount = config.match(/command_count = (\d+)/)?.[1];
        const appCount = config.match(/app_count = (\d+)/)?.[1];


        // Step 2: Check version consistency
        const hasVersionBadge = baseHtml.includes('v8.0.0');

        // Step 3: Check base URL consistency
        const baseUrl = config.match(/base_url = "([^"]+)"/)?.[1];

        // Step 4: Check glossary data consistency
        if (fs.existsSync('static/js/glossary-data.js')) {
            const glossaryData = fs.readFileSync('static/js/glossary-data.js', 'utf8');
            const entryCount = (glossaryData.match(/title:/g) || []).length;
            const hasValidStructure = glossaryData.includes('window.__GLOSSARY_DATA__');

        }

        return agentCount && commandCount && appCount && baseUrl;
    } catch (error) {
        return false;
    }
}

function runFullIntegrationWorkflowTest() {

    const results = {
        glossaryHover: testGlossaryHoverWorkflow(),
        navigationIntegration: testNavigationIntegrationWorkflow(),
        contentCrossReference: testContentCrossReferenceWorkflow(),
        searchIntegration: testSearchIntegrationWorkflow(),
        performanceIntegration: testPerformanceWorkflow(),
        dataConsistency: testDataConsistencyWorkflow()
    };


    const passedTests = Object.values(results).filter(r => r).length;
    const totalTests = Object.keys(results).length;

    Object.entries(results).forEach(([workflow, passed]) => {
    });


    // Critical workflow analysis

    const allCriticalPassed = results.glossaryHover && results.navigationIntegration && results.contentCrossReference;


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
