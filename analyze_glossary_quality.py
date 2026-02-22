#!/usr/bin/env python3
"""
Comprehensive Glossary Quality Metrics Analysis

Analyzes all glossary markdown files and generates detailed quality metrics.
"""

import os
import re
import json
from pathlib import Path
from collections import defaultdict, Counter
from typing import Dict, List, Tuple, Any
import statistics

def parse_frontmatter(content: str) -> Tuple[Dict[str, Any], str]:
    """Parse YAML frontmatter from markdown content."""
    if not content.startswith('---\n'):
        return {}, content

    parts = content.split('---\n', 2)
    if len(parts) < 3:
        return {}, content

    frontmatter_text = parts[1]
    body = parts[2]

    # Simple YAML parsing for our needs
    frontmatter = {}
    extra_section = {}
    in_extra = False

    for line in frontmatter_text.split('\n'):
        line = line.strip()
        if not line or line.startswith('#'):
            continue

        if line == '[extra]':
            in_extra = True
            continue
        elif line.startswith('[') and line.endswith(']'):
            in_extra = False
            continue

        if '=' in line:
            key, value = line.split('=', 1)
            key = key.strip()
            value = value.strip().strip('"\'')

            if in_extra:
                extra_section[key] = value
            else:
                frontmatter[key] = value

    if extra_section:
        frontmatter['extra'] = extra_section

    return frontmatter, body

def count_sections(content: str) -> int:
    """Count ## level sections."""
    return len(re.findall(r'^## ', content, re.MULTILINE))

def count_cross_references(content: str) -> int:
    """Count @/glossary/ cross-references."""
    return len(re.findall(r'@/glossary/[^)\s]+', content))

def has_code_examples(content: str) -> bool:
    """Check if content has code examples."""
    return bool(re.search(r'```\w+', content))

def has_footer(content: str) -> bool:
    """Check if content has footer section."""
    return bool(re.search(r'^---\s*$.*?^## ', content, re.MULTILINE | re.DOTALL))

def count_words(content: str) -> int:
    """Count words in markdown content, excluding frontmatter and code blocks."""
    # Remove code blocks
    content = re.sub(r'```[\s\S]*?```', '', content)
    # Remove inline code
    content = re.sub(r'`[^`]+`', '', content)
    # Remove markdown formatting
    content = re.sub(r'[#*_\[\]()]+', ' ', content)
    # Remove URLs
    content = re.sub(r'https?://[^\s]+', '', content)
    # Count words
    words = re.findall(r'\b\w+\b', content)
    return len(words)

def calculate_quality_score(metrics: Dict[str, Any]) -> float:
    """Calculate quality score based on metrics."""
    score = 0.0

    # Word count (50 points max)
    word_count = metrics['word_count']
    if word_count >= 1500:
        score += 50
    elif word_count >= 1000:
        score += 35
    elif word_count >= 500:
        score += 20
    elif word_count >= 250:
        score += 10

    # Section structure (25 points max)
    section_count = metrics['section_count']
    if section_count >= 8:
        score += 25
    elif section_count >= 6:
        score += 20
    elif section_count >= 4:
        score += 15
    elif section_count >= 2:
        score += 10

    # Extra metadata (15 points max)
    extra_keys = metrics.get('extra_keys', 0)
    if extra_keys >= 5:
        score += 15
    elif extra_keys >= 3:
        score += 10
    elif extra_keys >= 1:
        score += 5

    # Cross-references (10 points max)
    xref_count = metrics['cross_references']
    if xref_count >= 5:
        score += 10
    elif xref_count >= 3:
        score += 7
    elif xref_count >= 1:
        score += 3

    return min(score, 100.0)

def analyze_file(filepath: Path) -> Dict[str, Any]:
    """Analyze a single glossary file."""
    try:
        with open(filepath, 'r', encoding='utf-8') as f:
            content = f.read()

        frontmatter, body = parse_frontmatter(content)

        metrics = {
            'filename': filepath.name,
            'filepath': str(filepath),
            'word_count': count_words(body),
            'section_count': count_sections(body),
            'cross_references': count_cross_references(body),
            'has_code_examples': has_code_examples(body),
            'has_footer': has_footer(content),
            'has_extra_metadata': 'extra' in frontmatter,
            'extra_keys': len(frontmatter.get('extra', {})),
            'frontmatter_keys': len(frontmatter),
            'char_count': len(body),
            'line_count': len(body.split('\n'))
        }

        metrics['quality_score'] = calculate_quality_score(metrics)

        return metrics

    except Exception as e:
        return {
            'filename': filepath.name,
            'filepath': str(filepath),
            'error': str(e),
            'quality_score': 0
        }

def generate_statistics(all_metrics: List[Dict[str, Any]]) -> Dict[str, Any]:
    """Generate comprehensive statistics."""
    valid_metrics = [m for m in all_metrics if 'error' not in m]

    if not valid_metrics:
        return {'error': 'No valid metrics found'}

    # Quality score statistics
    scores = [m['quality_score'] for m in valid_metrics]
    word_counts = [m['word_count'] for m in valid_metrics]
    section_counts = [m['section_count'] for m in valid_metrics]
    xref_counts = [m['cross_references'] for m in valid_metrics]
    extra_keys_counts = [m['extra_keys'] for m in valid_metrics]

    stats = {
        'total_files': len(all_metrics),
        'valid_files': len(valid_metrics),
        'error_files': len(all_metrics) - len(valid_metrics),

        'quality_scores': {
            'mean': statistics.mean(scores),
            'median': statistics.median(scores),
            'min': min(scores),
            'max': max(scores),
            'std_dev': statistics.stdev(scores) if len(scores) > 1 else 0,
            'distribution': {
                '90-100': len([s for s in scores if s >= 90]),
                '80-89': len([s for s in scores if 80 <= s < 90]),
                '70-79': len([s for s in scores if 70 <= s < 80]),
                '60-69': len([s for s in scores if 60 <= s < 70]),
                '50-59': len([s for s in scores if 50 <= s < 60]),
                'below-50': len([s for s in scores if s < 50])
            }
        },

        'word_counts': {
            'mean': statistics.mean(word_counts),
            'median': statistics.median(word_counts),
            'min': min(word_counts),
            'max': max(word_counts),
            'distribution': {
                '2000+': len([w for w in word_counts if w >= 2000]),
                '1500-1999': len([w for w in word_counts if 1500 <= w < 2000]),
                '1000-1499': len([w for w in word_counts if 1000 <= w < 1500]),
                '500-999': len([w for w in word_counts if 500 <= w < 1000]),
                '250-499': len([w for w in word_counts if 250 <= w < 500]),
                'below-250': len([w for w in word_counts if w < 250])
            }
        },

        'section_counts': {
            'mean': statistics.mean(section_counts),
            'median': statistics.median(section_counts),
            'min': min(section_counts),
            'max': max(section_counts),
            'distribution': Counter(section_counts)
        },

        'cross_references': {
            'mean': statistics.mean(xref_counts),
            'median': statistics.median(xref_counts),
            'total': sum(xref_counts),
            'files_with_xrefs': len([x for x in xref_counts if x > 0]),
            'max_in_single_file': max(xref_counts)
        },

        'metadata': {
            'files_with_extra': len([m for m in valid_metrics if m['has_extra_metadata']]),
            'avg_extra_keys': statistics.mean(extra_keys_counts),
            'files_with_code': len([m for m in valid_metrics if m['has_code_examples']]),
            'files_with_footer': len([m for m in valid_metrics if m['has_footer']])
        }
    }

    return stats

def main():
    """Main analysis function."""
    glossary_dir = Path('/Users/korczis/dev/prismatic-platform/sites/promo/content/glossary')

    print("🔍 COMPREHENSIVE GLOSSARY QUALITY METRICS ANALYSIS")
    print("=" * 60)
    print(f"Analyzing glossary directory: {glossary_dir}")
    print()

    # Find all markdown files
    md_files = list(glossary_dir.glob('*.md'))
    print(f"Found {len(md_files)} markdown files")

    # Analyze all files
    print("Analyzing files...")
    all_metrics = []

    for i, filepath in enumerate(md_files, 1):
        if i % 50 == 0:
            print(f"  Progress: {i}/{len(md_files)} files")

        metrics = analyze_file(filepath)
        all_metrics.append(metrics)

    print(f"Analysis complete: {len(all_metrics)} files processed")
    print()

    # Generate statistics
    stats = generate_statistics(all_metrics)

    # Print comprehensive report
    print("📊 QUALITY METRICS SUMMARY")
    print("=" * 40)
    print(f"Total Files: {stats['total_files']}")
    print(f"Valid Files: {stats['valid_files']}")
    print(f"Error Files: {stats['error_files']}")
    print()

    print("🏆 QUALITY SCORES")
    print("-" * 20)
    qs = stats['quality_scores']
    print(f"Mean Score: {qs['mean']:.1f}")
    print(f"Median Score: {qs['median']:.1f}")
    print(f"Range: {qs['min']:.1f} - {qs['max']:.1f}")
    print(f"Std Dev: {qs['std_dev']:.1f}")
    print()
    print("Score Distribution:")
    for range_name, count in qs['distribution'].items():
        percentage = (count / stats['valid_files']) * 100
        print(f"  {range_name}: {count} files ({percentage:.1f}%)")
    print()

    print("📝 WORD COUNTS")
    print("-" * 15)
    wc = stats['word_counts']
    print(f"Mean: {wc['mean']:.0f} words")
    print(f"Median: {wc['median']:.0f} words")
    print(f"Range: {wc['min']} - {wc['max']} words")
    print()
    print("Word Count Distribution:")
    for range_name, count in wc['distribution'].items():
        percentage = (count / stats['valid_files']) * 100
        print(f"  {range_name}: {count} files ({percentage:.1f}%)")
    print()

    print("🔗 CROSS-REFERENCES")
    print("-" * 18)
    xr = stats['cross_references']
    print(f"Total cross-references: {xr['total']}")
    print(f"Files with cross-references: {xr['files_with_xrefs']} ({(xr['files_with_xrefs']/stats['valid_files']*100):.1f}%)")
    print(f"Average per file: {xr['mean']:.1f}")
    print(f"Maximum in single file: {xr['max_in_single_file']}")
    print()

    print("📋 METADATA & STRUCTURE")
    print("-" * 22)
    md = stats['metadata']
    print(f"Files with [extra] metadata: {md['files_with_extra']} ({(md['files_with_extra']/stats['valid_files']*100):.1f}%)")
    print(f"Average [extra] keys: {md['avg_extra_keys']:.1f}")
    print(f"Files with code examples: {md['files_with_code']} ({(md['files_with_code']/stats['valid_files']*100):.1f}%)")
    print(f"Files with footer: {md['files_with_footer']} ({(md['files_with_footer']/stats['valid_files']*100):.1f}%)")
    print()

    # Top performers
    valid_metrics = [m for m in all_metrics if 'error' not in m]
    top_performers = sorted(valid_metrics, key=lambda x: x['quality_score'], reverse=True)[:10]

    print("🌟 TOP 10 PERFORMERS")
    print("-" * 20)
    for i, metrics in enumerate(top_performers, 1):
        print(f"{i:2d}. {metrics['filename']:<35} Score: {metrics['quality_score']:5.1f} "
              f"({metrics['word_count']:4d} words, {metrics['section_count']:2d} sections)")
    print()

    # Files needing improvement
    low_performers = [m for m in valid_metrics if m['quality_score'] < 60]
    if low_performers:
        low_performers = sorted(low_performers, key=lambda x: x['quality_score'])

        print("⚠️  FILES NEEDING IMPROVEMENT (Score < 60)")
        print("-" * 40)
        for metrics in low_performers[:15]:  # Show worst 15
            print(f"   {metrics['filename']:<35} Score: {metrics['quality_score']:5.1f} "
                  f"({metrics['word_count']:4d} words, {metrics['section_count']:2d} sections)")

        if len(low_performers) > 15:
            print(f"   ... and {len(low_performers) - 15} more files")
        print()

    # Section distribution
    print("📑 SECTION COUNT DISTRIBUTION")
    print("-" * 28)
    sc = stats['section_counts']
    print(f"Average sections: {sc['mean']:.1f}")
    print(f"Section distribution:")
    for section_count, file_count in sorted(sc['distribution'].items()):
        percentage = (file_count / stats['valid_files']) * 100
        print(f"  {section_count:2d} sections: {file_count:3d} files ({percentage:4.1f}%)")
    print()

    # Summary insights
    print("💡 KEY INSIGHTS")
    print("-" * 15)

    high_quality = len([m for m in valid_metrics if m['quality_score'] >= 80])
    print(f"• {high_quality} files ({(high_quality/stats['valid_files']*100):.1f}%) achieve high quality (80+ score)")

    comprehensive = len([m for m in valid_metrics if m['word_count'] >= 1500])
    print(f"• {comprehensive} files ({(comprehensive/stats['valid_files']*100):.1f}%) are comprehensive (1500+ words)")

    well_structured = len([m for m in valid_metrics if m['section_count'] >= 6])
    print(f"• {well_structured} files ({(well_structured/stats['valid_files']*100):.1f}%) are well-structured (6+ sections)")

    interconnected = len([m for m in valid_metrics if m['cross_references'] >= 3])
    print(f"• {interconnected} files ({(interconnected/stats['valid_files']*100):.1f}%) are well-connected (3+ cross-refs)")

    print()
    print("🎯 RECOMMENDATIONS")
    print("-" * 17)

    if stats['quality_scores']['mean'] < 75:
        print("• Focus on expanding content for files under 1500 words")
    if xr['files_with_xrefs'] < stats['valid_files'] * 0.8:
        print("• Add more cross-references to improve interconnection")
    if md['files_with_extra'] < stats['valid_files'] * 0.9:
        print("• Ensure all files have comprehensive [extra] metadata")
    if well_structured < stats['valid_files'] * 0.7:
        print("• Improve structure by adding more logical sections")

    print("✅ Analysis complete!")

if __name__ == '__main__':
    main()