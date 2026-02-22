#!/usr/bin/env python3
"""
Quality Gap Analysis for Glossary Enhancement

Identifies specific quality gaps and provides actionable improvement recommendations.
"""

import os
import re
import json
from pathlib import Path
from typing import Dict, List, Tuple, Any

def parse_frontmatter(content: str) -> Tuple[Dict[str, Any], str]:
    """Parse YAML frontmatter from markdown content."""
    if not content.startswith('---\n'):
        return {}, content

    parts = content.split('---\n', 2)
    if len(parts) < 3:
        return {}, content

    frontmatter_text = parts[1]
    body = parts[2]

    # Simple YAML parsing
    frontmatter = {}
    extra_section = {}
    in_extra = False
    in_taxonomies = False

    for line in frontmatter_text.split('\n'):
        line = line.strip()
        if not line or line.startswith('#'):
            continue

        if line == '[extra]':
            in_extra = True
            in_taxonomies = False
            continue
        elif line == '[taxonomies]':
            in_taxonomies = True
            in_extra = False
            continue
        elif line.startswith('[') and line.endswith(']'):
            in_extra = False
            in_taxonomies = False
            continue

        if '=' in line:
            key, value = line.split('=', 1)
            key = key.strip()
            value = value.strip().strip('"\'[]').replace('"', '').replace("'", "")

            if in_extra:
                extra_section[key] = value
            elif in_taxonomies:
                # Skip taxonomies for now
                pass
            else:
                frontmatter[key] = value

    if extra_section:
        frontmatter['extra'] = extra_section

    return frontmatter, body

def analyze_quality_gaps(filepath: Path) -> Dict[str, Any]:
    """Analyze specific quality gaps for a file."""
    try:
        with open(filepath, 'r', encoding='utf-8') as f:
            content = f.read()

        frontmatter, body = parse_frontmatter(content)

        # Count metrics
        word_count = len(re.findall(r'\b\w+\b', re.sub(r'```[\s\S]*?```', '', body)))
        section_count = len(re.findall(r'^## ', body, re.MULTILINE))
        cross_refs = len(re.findall(r'@/glossary/[^)\s]+', body))

        # Quality components
        word_score = min(50, (word_count / 1500) * 50) if word_count < 1500 else 50
        section_score = min(25, (section_count / 8) * 25) if section_count < 8 else 25

        extra_keys = len(frontmatter.get('extra', {}))
        extra_score = min(15, (extra_keys / 5) * 15) if extra_keys < 5 else 15

        xref_score = min(10, (cross_refs / 5) * 10) if cross_refs < 5 else 10

        total_score = word_score + section_score + extra_score + xref_score

        gaps = []

        # Identify specific gaps
        if word_count < 1500:
            gaps.append({
                'type': 'word_count',
                'current': word_count,
                'target': 1500,
                'gap': 1500 - word_count,
                'priority': 'high' if word_count < 1000 else 'medium'
            })

        if section_count < 8:
            gaps.append({
                'type': 'sections',
                'current': section_count,
                'target': 8,
                'gap': 8 - section_count,
                'priority': 'medium'
            })

        if extra_keys < 5:
            gaps.append({
                'type': 'metadata',
                'current': extra_keys,
                'target': 5,
                'gap': 5 - extra_keys,
                'priority': 'low' if extra_keys >= 3 else 'medium'
            })

        if cross_refs < 5:
            gaps.append({
                'type': 'cross_references',
                'current': cross_refs,
                'target': 5,
                'gap': 5 - cross_refs,
                'priority': 'low' if cross_refs >= 3 else 'medium'
            })

        return {
            'filename': filepath.name,
            'word_count': word_count,
            'section_count': section_count,
            'cross_refs': cross_refs,
            'extra_keys': extra_keys,
            'total_score': total_score,
            'word_score': word_score,
            'section_score': section_score,
            'extra_score': extra_score,
            'xref_score': xref_score,
            'gaps': gaps,
            'category': frontmatter.get('extra', {}).get('category', 'unknown')
        }

    except Exception as e:
        return {
            'filename': filepath.name,
            'error': str(e),
            'total_score': 0
        }

def generate_improvement_plan(gap_analysis: List[Dict[str, Any]]) -> Dict[str, Any]:
    """Generate actionable improvement plan."""

    # Filter valid analysis
    valid_analysis = [a for a in gap_analysis if 'error' not in a]

    # Categorize by score ranges
    excellent = [a for a in valid_analysis if a['total_score'] >= 90]
    good = [a for a in valid_analysis if 80 <= a['total_score'] < 90]
    needs_improvement = [a for a in valid_analysis if a['total_score'] < 80]

    # Priority files (lowest scores first)
    priority_files = sorted(needs_improvement, key=lambda x: x['total_score'])

    # Gap type analysis
    word_gaps = [a for a in valid_analysis if any(g['type'] == 'word_count' for g in a['gaps'])]
    section_gaps = [a for a in valid_analysis if any(g['type'] == 'sections' for g in a['gaps'])]
    metadata_gaps = [a for a in valid_analysis if any(g['type'] == 'metadata' for g in a['gaps'])]
    xref_gaps = [a for a in valid_analysis if any(g['type'] == 'cross_references' for g in a['gaps'])]

    return {
        'summary': {
            'total_files': len(valid_analysis),
            'excellent': len(excellent),
            'good': len(good),
            'needs_improvement': len(needs_improvement)
        },
        'gap_types': {
            'word_count': len(word_gaps),
            'sections': len(section_gaps),
            'metadata': len(metadata_gaps),
            'cross_references': len(xref_gaps)
        },
        'priority_files': priority_files[:20],  # Top 20 priority files
        'category_analysis': analyze_by_category(valid_analysis)
    }

def analyze_by_category(analysis: List[Dict[str, Any]]) -> Dict[str, Any]:
    """Analyze quality by category."""
    categories = {}

    for item in analysis:
        category = item.get('category', 'unknown')
        if category not in categories:
            categories[category] = {
                'count': 0,
                'total_score': 0,
                'files': []
            }

        categories[category]['count'] += 1
        categories[category]['total_score'] += item['total_score']
        categories[category]['files'].append({
            'filename': item['filename'],
            'score': item['total_score']
        })

    # Calculate averages and sort
    for category in categories:
        categories[category]['avg_score'] = categories[category]['total_score'] / categories[category]['count']
        categories[category]['files'] = sorted(categories[category]['files'], key=lambda x: x['score'])

    return categories

def main():
    """Main gap analysis function."""
    glossary_dir = Path('/Users/korczis/dev/prismatic-platform/sites/promo/content/glossary')

    print("🔍 QUALITY GAP ANALYSIS")
    print("=" * 30)

    # Find all markdown files
    md_files = list(glossary_dir.glob('*.md'))
    print(f"Analyzing {len(md_files)} files for quality gaps...\n")

    # Analyze all files
    gap_analysis = []
    for filepath in md_files:
        analysis = analyze_quality_gaps(filepath)
        gap_analysis.append(analysis)

    # Generate improvement plan
    plan = generate_improvement_plan(gap_analysis)

    print("📊 QUALITY DISTRIBUTION")
    print("-" * 25)
    print(f"Excellent (90+):     {plan['summary']['excellent']:3d} files")
    print(f"Good (80-89):        {plan['summary']['good']:3d} files")
    print(f"Needs Improvement:   {plan['summary']['needs_improvement']:3d} files")
    print(f"Total:               {plan['summary']['total_files']:3d} files")
    print()

    print("🎯 GAP TYPE BREAKDOWN")
    print("-" * 22)
    print(f"Word Count gaps:     {plan['gap_types']['word_count']:3d} files")
    print(f"Section gaps:        {plan['gap_types']['sections']:3d} files")
    print(f"Metadata gaps:       {plan['gap_types']['metadata']:3d} files")
    print(f"Cross-ref gaps:      {plan['gap_types']['cross_references']:3d} files")
    print()

    if plan['priority_files']:
        print("⚠️  PRIORITY IMPROVEMENT TARGETS")
        print("-" * 32)
        for i, file_info in enumerate(plan['priority_files'][:15], 1):
            gaps_desc = []
            for gap in file_info['gaps']:
                if gap['type'] == 'word_count':
                    gaps_desc.append(f"{gap['gap']} words")
                elif gap['type'] == 'sections':
                    gaps_desc.append(f"+{gap['gap']} sections")
                elif gap['type'] == 'metadata':
                    gaps_desc.append(f"+{gap['gap']} metadata")
                elif gap['type'] == 'cross_references':
                    gaps_desc.append(f"+{gap['gap']} xrefs")

            print(f"{i:2d}. {file_info['filename']:<35} Score: {file_info['total_score']:5.1f} Needs: {', '.join(gaps_desc)}")

        if len(plan['priority_files']) > 15:
            print(f"    ... and {len(plan['priority_files']) - 15} more files")
        print()

    print("📈 CATEGORY PERFORMANCE")
    print("-" * 23)
    categories = plan['category_analysis']
    sorted_categories = sorted(categories.items(), key=lambda x: x[1]['avg_score'], reverse=True)

    for category, stats in sorted_categories:
        lowest_files = stats['files'][:3]  # 3 lowest scoring files in category
        print(f"{category:<20} Avg: {stats['avg_score']:5.1f} ({stats['count']:3d} files)")
        for file_info in lowest_files:
            if file_info['score'] < 80:
                print(f"  └─ {file_info['filename']:<30} {file_info['score']:5.1f}")
    print()

    print("💡 IMPROVEMENT STRATEGY")
    print("-" * 23)

    # Quick wins
    quick_wins = [f for f in plan['priority_files'] if f['total_score'] > 75]
    if quick_wins:
        print(f"🎯 Quick wins ({len(quick_wins)} files): Focus on minor content expansion")

    # Major rework needed
    major_rework = [f for f in plan['priority_files'] if f['total_score'] <= 60]
    if major_rework:
        print(f"🔧 Major rework ({len(major_rework)} files): Comprehensive content development needed")

    # Most common gaps
    word_count_issues = plan['gap_types']['word_count']
    if word_count_issues > 0:
        print(f"📝 Content expansion: {word_count_issues} files need word count increases")

    metadata_issues = plan['gap_types']['metadata']
    if metadata_issues > plan['summary']['total_files'] * 0.1:  # More than 10%
        print(f"🏷️  Metadata enhancement: {metadata_issues} files need better [extra] sections")

    print("\n✅ Gap analysis complete!")

    # Export detailed results for further analysis
    output_file = '/Users/korczis/dev/prismatic-platform/glossary_gap_analysis.json'
    with open(output_file, 'w') as f:
        json.dump({
            'summary': plan['summary'],
            'gap_types': plan['gap_types'],
            'priority_files': plan['priority_files'],
            'category_analysis': plan['category_analysis']
        }, f, indent=2)

    print(f"📁 Detailed results exported to: {output_file}")

if __name__ == '__main__':
    main()