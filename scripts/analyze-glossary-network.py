#!/usr/bin/env python3
"""
Glossary Network Validation Script
Analyzes cross-reference integrity across 602 glossary terms
"""

import os
import re
import json
from pathlib import Path
from collections import Counter, defaultdict

# Base path for glossary
GLOSSARY_PATH = Path("sites/promo/content/glossary")
CROSS_REF_PATTERN = r'@/glossary/([a-zA-Z0-9_-]+)\.md'

def scan_glossary_files():
    """Scan all glossary files and extract cross-references"""
    results = {
        'total_files': 0,
        'total_references': 0,
        'valid_references': 0,
        'broken_references': [],
        'reference_map': defaultdict(list),  # term -> [files that reference it]
        'outbound_map': defaultdict(list),   # file -> [terms it references]
        'all_terms': set(),
        'referenced_terms': Counter()
    }

    # First pass: collect all existing terms
    for md_file in GLOSSARY_PATH.glob("*.md"):
        if md_file.name == "_index.md":
            continue
        term_name = md_file.stem
        results['all_terms'].add(term_name)

    results['total_files'] = len(results['all_terms'])
    print(f"Found {results['total_files']} glossary terms")

    # Second pass: extract cross-references
    for md_file in GLOSSARY_PATH.glob("*.md"):
        if md_file.name == "_index.md":
            continue

        source_term = md_file.stem

        try:
            content = md_file.read_text(encoding='utf-8')
            references = re.findall(CROSS_REF_PATTERN, content)

            for ref_term in references:
                # Navigation references to _index.md are valid section links,
                # not term-to-term cross-references — skip from validation.
                if ref_term == "_index":
                    continue

                results['total_references'] += 1
                results['referenced_terms'][ref_term] += 1
                results['outbound_map'][source_term].append(ref_term)

                if ref_term in results['all_terms']:
                    results['valid_references'] += 1
                    results['reference_map'][ref_term].append(source_term)
                else:
                    results['broken_references'].append({
                        'source': source_term,
                        'target': ref_term,
                        'file': str(md_file)
                    })

        except Exception as e:
            print(f"Error processing {md_file}: {e}")

    return results

def generate_network_report(results):
    """Generate comprehensive network analysis report"""

    # Calculate statistics
    broken_count = len(results['broken_references'])
    validity_rate = (results['valid_references'] / results['total_references']) * 100 if results['total_references'] > 0 else 0

    # Find most referenced terms
    top_referenced = results['referenced_terms'].most_common(20)

    # Find terms with no incoming references
    unreferenced = []
    for term in results['all_terms']:
        if term not in results['referenced_terms']:
            unreferenced.append(term)

    # Find terms with few outbound references
    low_outbound = []
    for term in results['all_terms']:
        outbound_count = len(results['outbound_map'].get(term, []))
        if outbound_count <= 1:
            low_outbound.append((term, outbound_count))

    # Network density analysis
    max_possible_refs = results['total_files'] * (results['total_files'] - 1)
    network_density = (results['total_references'] / max_possible_refs) * 100 if max_possible_refs > 0 else 0

    report = f"""
# GLOSSARY NETWORK VALIDATION REPORT
Generated: $(date +"%Y-%m-%d %H:%M:%S")

## EXECUTIVE SUMMARY
- **Total Glossary Terms**: {results['total_files']}
- **Total Cross-References**: {results['total_references']}
- **Valid References**: {results['valid_references']}
- **Broken References**: {broken_count}
- **Validity Rate**: {validity_rate:.2f}%
- **Network Density**: {network_density:.4f}%

## NETWORK INTEGRITY STATUS
{'✅ PASSED' if broken_count == 0 else '❌ FAILED'} - Cross-reference integrity {'verified' if broken_count == 0 else f'compromised ({broken_count} broken links)'}

## BROKEN REFERENCES ANALYSIS
"""

    if broken_count > 0:
        report += f"**{broken_count} BROKEN INTERNAL LINKS FOUND:**\n\n"
        for broken in results['broken_references']:
            report += f"- `{broken['source']}.md` → `{broken['target']}.md` (MISSING)\n"
    else:
        report += "✅ **ZERO BROKEN REFERENCES** - All internal links valid\n"

    report += f"""
## TOP REFERENCED TERMS (Network Hubs)
The following terms are most frequently referenced by other glossary entries:

"""

    for i, (term, count) in enumerate(top_referenced, 1):
        report += f"{i:2d}. **{term}** ({count} references)\n"

    report += f"""
## UNREFERENCED TERMS ({len(unreferenced)} terms)
Terms with NO incoming references (potential isolation):

"""

    for term in sorted(unreferenced):
        report += f"- {term}\n"

    report += f"""
## LOW CONNECTIVITY TERMS ({len(low_outbound)} terms)
Terms with 0-1 outbound references (potential expansion candidates):

"""

    for term, count in sorted(low_outbound):
        report += f"- **{term}** ({count} outbound)\n"

    report += f"""
## NETWORK RECOMMENDATIONS

### Cross-Reference Enhancement
1. **Bridge Unreferenced Terms**: {len(unreferenced)} terms need incoming references
2. **Expand Low-Connectivity Terms**: {len(low_outbound)} terms could reference related concepts
3. **Network Density**: Current {network_density:.4f}% - target 0.1-0.2% for good connectivity

### Priority Actions
1. {'✅ COMPLETE' if broken_count == 0 else f'❌ FIX {broken_count} BROKEN REFERENCES'}
2. Create references TO unreferenced terms from related entries
3. Add outbound references FROM low-connectivity terms
4. Consider creating topic clusters around hub terms

## NETWORK TOPOLOGY ANALYSIS
- **Hub Terms (10+ references)**: {len([t for t, c in top_referenced if c >= 10])}
- **Well-Connected (5+ references)**: {len([t for t, c in top_referenced if c >= 5])}
- **Moderately Connected (2-4 references)**: {len([t for t, c in results['referenced_terms'].items() if 2 <= c <= 4])}
- **Isolated (0-1 references)**: {len(unreferenced) + len([t for t, c in results['referenced_terms'].items() if c == 1])}

---
Report generated by Glossary Network Validator v1.0
"""

    return report

def main():
    """Main execution function"""
    print("🔍 GLOSSARY NETWORK VALIDATION - Starting Analysis...")

    # Change to repository root
    os.chdir("/Users/korczis/dev/prismatic-platform")

    # Scan glossary files
    results = scan_glossary_files()

    # Generate report
    report = generate_network_report(results)

    # Save results
    results_file = Path(".claude/reports/glossary-network-validation.json")
    results_file.parent.mkdir(parents=True, exist_ok=True)

    # Convert sets to lists for JSON serialization
    json_results = {
        'total_files': results['total_files'],
        'total_references': results['total_references'],
        'valid_references': results['valid_references'],
        'broken_references': results['broken_references'],
        'reference_map': dict(results['reference_map']),
        'outbound_map': dict(results['outbound_map']),
        'all_terms': list(results['all_terms']),
        'referenced_terms': dict(results['referenced_terms'])
    }

    with open(results_file, 'w') as f:
        json.dump(json_results, f, indent=2)

    # Save report
    report_file = Path(".claude/reports/glossary-network-validation-report.md")
    with open(report_file, 'w') as f:
        f.write(report)

    print("✅ Analysis complete!")
    print(f"📊 Results: {results_file}")
    print(f"📋 Report: {report_file}")

    # Return key metrics
    broken_count = len(results['broken_references'])
    print(f"""
🎯 KEY METRICS:
- Files: {results['total_files']}
- References: {results['total_references']}
- Valid: {results['valid_references']}
- Broken: {broken_count}
- Status: {'✅ PASSED' if broken_count == 0 else '❌ FAILED'}
""")

if __name__ == "__main__":
    main()