#!/usr/bin/env python3
"""
Corrected Quality Analysis - Fixed frontmatter parsing

Properly parses TOML-style frontmatter with [extra] sections.
"""

import os
import re
import json
from pathlib import Path
from typing import Dict, List, Tuple, Any
import statistics

def parse_frontmatter(content: str) -> Tuple[Dict[str, Any], str]:
    """Parse TOML-style frontmatter from markdown content."""
    if not content.startswith('+++\n'):
        return {}, content

    parts = content.split('+++\n', 2)
    if len(parts) < 3:
        return {}, content

    frontmatter_text = parts[1]
    body = parts[2]

    # Parse TOML-like frontmatter
    frontmatter = {}
    extra_section = {}
    taxonomies_section = {}
    current_section = 'root'

    for line in frontmatter_text.split('\n'):
        line = line.strip()
        if not line or line.startswith('#'):
            continue

        if line == '[extra]':
            current_section = 'extra'
            continue
        elif line == '[taxonomies]':
            current_section = 'taxonomies'
            continue
        elif line.startswith('[') and line.endswith(']'):
            current_section = 'other'
            continue

        if '=' in line:
            key, value = line.split('=', 1)
            key = key.strip()
            value = value.strip().strip('"\'')

            # Handle array values
            if value.startswith('[') and value.endswith(']'):
                # Parse array - count elements
                array_content = value[1:-1].strip()
                if array_content:
                    # Count comma-separated elements
                    elements = [elem.strip().strip('"\'') for elem in array_content.split(',')]
                    value = len([elem for elem in elements if elem])
                else:
                    value = 0
            else:
                # Regular string value - just store
                pass

            if current_section == 'extra':
                extra_section[key] = value
            elif current_section == 'taxonomies':
                taxonomies_section[key] = value
            elif current_section == 'root':
                frontmatter[key] = value

    if extra_section:
        frontmatter['extra'] = extra_section
    if taxonomies_section:
        frontmatter['taxonomies'] = taxonomies_section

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

    # Extra metadata (15 points max) - properly count keys
    extra_keys = metrics.get('extra_keys', 0)
    if extra_keys >= 5:
        score += 15
    elif extra_keys >= 4:
        score += 12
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
        extra_data = frontmatter.get('extra', {})

        metrics = {
            'filename': filepath.name,
            'filepath': str(filepath),
            'word_count': count_words(body),
            'section_count': count_sections(body),
            'cross_references': count_cross_references(body),
            'has_code_examples': has_code_examples(body),
            'has_extra_metadata': bool(extra_data),
            'extra_keys': len(extra_data),
            'extra_data': extra_data,  # For debugging
            'frontmatter_keys': len(frontmatter),
            'char_count': len(body),
            'line_count': len(body.split('\n')),
            'category': extra_data.get('category', 'unknown')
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

def main():
    """Main analysis function."""
    glossary_dir = Path('/Users/korczis/dev/prismatic-platform/sites/promo/content/glossary')

    print("🔍 CORRECTED COMPREHENSIVE GLOSSARY QUALITY ANALYSIS")
    print("=" * 60)

    # Find all markdown files
    md_files = list(glossary_dir.glob('*.md'))
    print(f"Analyzing {len(md_files)} files...")

    # Analyze sample files first to debug
    sample_files = md_files[:5]
    print("\n🔬 SAMPLE ANALYSIS (First 5 files)")
    print("-" * 40)

    for filepath in sample_files:
        metrics = analyze_file(filepath)
        print(f"\n{metrics['filename']}:")
        print(f"  Extra keys: {metrics['extra_keys']} -> {list(metrics.get('extra_data', {}).keys())}")
        print(f"  Word count: {metrics['word_count']}")
        print(f"  Sections: {metrics['section_count']}")
        print(f"  Cross-refs: {metrics['cross_references']}")
        print(f"  Quality score: {metrics['quality_score']:.1f}")

    # Analyze all files
    print(f"\n📊 ANALYZING ALL {len(md_files)} FILES")
    print("-" * 40)

    all_metrics = []
    for filepath in md_files:
        metrics = analyze_file(filepath)
        all_metrics.append(metrics)

    valid_metrics = [m for m in all_metrics if 'error' not in m]

    # Statistics
    scores = [m['quality_score'] for m in valid_metrics]
    word_counts = [m['word_count'] for m in valid_metrics]
    extra_keys_counts = [m['extra_keys'] for m in valid_metrics]

    print(f"\n📈 RESULTS")
    print("-" * 15)
    print(f"Mean quality score: {statistics.mean(scores):.1f}")
    print(f"Score range: {min(scores):.1f} - {max(scores):.1f}")
    print(f"Files with [extra] metadata: {len([m for m in valid_metrics if m['has_extra_metadata']])} ({len([m for m in valid_metrics if m['has_extra_metadata']])/len(valid_metrics)*100:.1f}%)")
    print(f"Average [extra] keys: {statistics.mean(extra_keys_counts):.1f}")

    # Score distribution
    print(f"\nScore distribution:")
    print(f"  90-100: {len([s for s in scores if s >= 90])} files")
    print(f"  80-89:  {len([s for s in scores if 80 <= s < 90])} files")
    print(f"  70-79:  {len([s for s in scores if 70 <= s < 80])} files")
    print(f"  60-69:  {len([s for s in scores if 60 <= s < 70])} files")
    print(f"  <60:    {len([s for s in scores if s < 60])} files")

    # Files needing improvement
    low_scores = [m for m in valid_metrics if m['quality_score'] < 80]
    if low_scores:
        low_scores = sorted(low_scores, key=lambda x: x['quality_score'])
        print(f"\n⚠️  FILES WITH SCORE < 80 ({len(low_scores)} files)")
        print("-" * 35)
        for m in low_scores[:10]:
            gaps = []
            if m['word_count'] < 1500:
                gaps.append(f"-{1500-m['word_count']}w")
            if m['section_count'] < 8:
                gaps.append(f"-{8-m['section_count']}s")
            if m['extra_keys'] < 5:
                gaps.append(f"-{5-m['extra_keys']}m")
            if m['cross_references'] < 5:
                gaps.append(f"-{5-m['cross_references']}x")

            print(f"  {m['filename']:<35} {m['quality_score']:5.1f} ({', '.join(gaps)})")

    print("\n✅ Corrected analysis complete!")

if __name__ == '__main__':
    main()