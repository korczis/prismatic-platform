#!/usr/bin/env python3
"""
Enhance all promo site markdown files with standardized high-quality frontmatter.

Adds missing fields: keywords, tags, author, reading_time, word_count,
date_created, date_modified, quality_score, see_also.

Idempotent - only adds fields that don't already exist.
Handles _index.md vs page files differently (Zola constraints).
"""

import os
import re
import sys
import json
from pathlib import Path
from datetime import date
from collections import Counter

CONTENT_DIR = "sites/promo/content"
TODAY = "2026-02-23"
AUTHOR = 'Tomas Korcak (korczis)'
WORDS_PER_MINUTE = 200

# Section -> default see_also cross-references
SECTION_SEE_ALSO = {
    "agents": ["commands", "apps", "glossary", "capabilities"],
    "commands": ["agents", "glossary", "capabilities"],
    "glossary": ["capabilities", "architecture", "agents"],
    "technologies": ["apps", "glossary", "architecture"],
    "capabilities": ["glossary", "agents", "architecture"],
    "osint": ["agents", "apps", "capabilities"],
    "apps": ["technologies", "agents", "glossary"],
    "architecture": ["capabilities", "technologies", "glossary"],
    "about": ["capabilities", "architecture", "teams"],
    "academy": ["glossary", "capabilities", "technologies"],
    "api": ["apps", "technologies", "agents"],
    "applications": ["apps", "technologies", "agents"],
    "blog": ["capabilities", "architecture", "about"],
    "dd": ["osint", "capabilities", "agents"],
    "developers": ["api", "technologies", "apps"],
    "executive": ["capabilities", "architecture", "about"],
    "faq": ["glossary", "capabilities", "about"],
    "hub": ["agents", "capabilities", "technologies"],
    "lab": ["technologies", "capabilities", "agents"],
    "registry": ["agents", "commands", "glossary"],
    "teams": ["agents", "capabilities", "architecture"],
}

# Section-specific default images
SECTION_IMAGES = {
    "agents": "/images/sections/agents.png",
    "commands": "/images/sections/commands.png",
    "glossary": "/images/sections/glossary.png",
    "technologies": "/images/sections/technologies.png",
    "capabilities": "/images/sections/capabilities.png",
    "osint": "/images/sections/osint.png",
    "apps": "/images/sections/apps.png",
    "architecture": "/images/sections/architecture.png",
    "about": "/images/sections/about.png",
    "academy": "/images/sections/academy.png",
    "api": "/images/sections/api.png",
    "applications": "/images/sections/applications.png",
    "blog": "/images/sections/blog.png",
    "dd": "/images/sections/dd.png",
    "developers": "/images/sections/developers.png",
    "executive": "/images/sections/executive.png",
    "faq": "/images/sections/faq.png",
    "hub": "/images/sections/hub.png",
    "lab": "/images/sections/lab.png",
    "registry": "/images/sections/registry.png",
    "teams": "/images/sections/teams.png",
}

# Stop words for keyword extraction
STOP_WORDS = {
    'the', 'a', 'an', 'and', 'or', 'but', 'in', 'on', 'at', 'to', 'for',
    'of', 'with', 'by', 'from', 'is', 'are', 'was', 'were', 'be', 'been',
    'being', 'have', 'has', 'had', 'do', 'does', 'did', 'will', 'would',
    'could', 'should', 'may', 'might', 'shall', 'can', 'need', 'must',
    'it', 'its', 'this', 'that', 'these', 'those', 'i', 'you', 'he', 'she',
    'we', 'they', 'me', 'him', 'her', 'us', 'them', 'my', 'your', 'his',
    'our', 'their', 'which', 'who', 'whom', 'what', 'where', 'when', 'how',
    'not', 'no', 'nor', 'if', 'then', 'else', 'so', 'as', 'than', 'too',
    'very', 'just', 'about', 'above', 'after', 'again', 'all', 'also',
    'am', 'any', 'because', 'before', 'between', 'both', 'each', 'few',
    'get', 'got', 'here', 'into', 'more', 'most', 'new', 'now', 'only',
    'other', 'out', 'over', 'own', 'said', 'same', 'see', 'some', 'such',
    'take', 'through', 'under', 'up', 'use', 'used', 'using', 'well',
    'while', 'down', 'even', 'first', 'last', 'long', 'make', 'many',
    'much', 'off', 'once', 'one', 'still', 'two', 'way', 'made',
}


def parse_file(filepath):
    """Parse markdown file into frontmatter text, body text, and is_index flag."""
    with open(filepath, 'r', errors='ignore') as f:
        content = f.read()

    is_index = os.path.basename(filepath) == '_index.md'

    if not content.startswith('+++'):
        return '', content, is_index

    # Split on +++ delimiters
    parts = content.split('+++', 2)
    if len(parts) < 3:
        return '', content, is_index

    frontmatter = parts[1]
    body = parts[2]

    return frontmatter, body, is_index


def extract_toml_value(frontmatter, key):
    """Extract a value from TOML frontmatter text."""
    # Match key = value (handles strings, arrays, numbers)
    pattern = rf'^{re.escape(key)}\s*=\s*(.+?)$'
    match = re.search(pattern, frontmatter, re.MULTILINE)
    if match:
        return match.group(1).strip()
    return None


def has_field(frontmatter, key):
    """Check if a field exists in frontmatter (either root or [extra])."""
    pattern = rf'^\s*{re.escape(key)}\s*='
    return bool(re.search(pattern, frontmatter, re.MULTILINE))


def count_words(body):
    """Count words in body text, excluding code blocks and markdown syntax."""
    # Remove code blocks
    text = re.sub(r'```[\s\S]*?```', '', body)
    # Remove inline code
    text = re.sub(r'`[^`]+`', '', text)
    # Remove markdown links but keep text
    text = re.sub(r'\[([^\]]+)\]\([^\)]+\)', r'\1', text)
    # Remove headers markers
    text = re.sub(r'^#+\s+', '', text, flags=re.MULTILINE)
    # Remove HTML tags
    text = re.sub(r'<[^>]+>', '', text)
    # Remove table separators
    text = re.sub(r'\|[-:]+\|', '', text)
    # Split and count
    words = [w for w in text.split() if len(w) > 1]
    return len(words)


def count_sections(body):
    """Count ## headers in body."""
    return len(re.findall(r'^##\s+', body, re.MULTILINE))


def count_crossrefs(body):
    """Count @/ internal links."""
    return len(re.findall(r'@/', body))


def extract_keywords(title, description, body, section, category=''):
    """Generate keywords from content analysis."""
    keywords = []

    # Title words (high priority)
    if title:
        clean_title = re.sub(r'[^a-zA-Z0-9\s-]', '', title)
        title_words = [w for w in clean_title.split() if w.lower() not in STOP_WORDS and len(w) > 2]
        keywords.extend(title_words)

    # Description key phrases (filter common words)
    if description:
        clean_desc = re.sub(r'[^a-zA-Z0-9\s-]', '', description)
        desc_words = [w for w in clean_desc.split() if w.lower() not in STOP_WORDS and len(w) > 3 and not w[0].islower()]
        if not desc_words:
            desc_words = [w for w in clean_desc.split() if w.lower() not in STOP_WORDS and len(w) > 4]
        keywords.extend(desc_words[:6])

    # Section and category
    if section:
        keywords.append(section.replace('-', ' '))
    if category:
        keywords.append(category.replace('-', ' '))

    # Add platform context
    keywords.append("Prismatic Platform")

    # Extract top body terms (capitalized/technical terms, single line only)
    body_text = re.sub(r'```[\s\S]*?```', '', body)
    # Only match single words or short phrases on same line
    tech_terms = re.findall(r'\b[A-Z][a-zA-Z]{2,}(?:\s+[A-Z][a-zA-Z]{2,})?\b', body_text)
    term_counts = Counter(tech_terms)
    top_terms = [t for t, _ in term_counts.most_common(5)
                 if t.lower() not in STOP_WORDS and len(t) > 3 and len(t) < 40 and '\n' not in t]
    keywords.extend(top_terms)

    # Deduplicate while preserving order
    seen = set()
    unique = []
    for kw in keywords:
        kw_lower = kw.lower()
        if kw_lower not in seen and len(kw) > 2:
            seen.add(kw_lower)
            unique.append(kw)

    return unique[:10]


def generate_tags(title, section, category='', existing_tags=None):
    """Generate tags based on section, category, and title."""
    tags = []

    # Section tag
    if section:
        tags.append(section.lower().replace(' ', '-'))

    # Category tag
    if category:
        cat = category.lower().replace(' ', '-').strip('"').strip("'")
        if cat and cat != section:
            tags.append(cat)

    # Title-derived tag
    if title:
        slug = re.sub(r'[^a-z0-9-]', '', title.lower().replace(' ', '-').replace('/', '-'))
        slug = slug.strip('-')  # Remove leading/trailing dashes
        if slug and slug not in tags and len(slug) > 1:
            tags.append(slug)

    # Platform tag
    tags.append("prismatic")

    # Deduplicate
    seen = set()
    unique = []
    for t in tags:
        if t not in seen and t:
            seen.add(t)
            unique.append(t)

    return unique[:6]


def calculate_quality_score(word_count, section_count, crossref_count, frontmatter_fields):
    """Calculate quality score 0-100."""
    score = 0

    # Word count: 0-50 points
    if word_count >= 2500:
        score += 50
    elif word_count >= 1500:
        score += 40
    elif word_count >= 800:
        score += 30
    elif word_count >= 400:
        score += 20
    elif word_count >= 200:
        score += 10

    # Section structure: 0-25 points
    if section_count >= 10:
        score += 25
    elif section_count >= 8:
        score += 20
    elif section_count >= 5:
        score += 15
    elif section_count >= 3:
        score += 10
    elif section_count >= 1:
        score += 5

    # Cross-references: 0-15 points
    if crossref_count >= 8:
        score += 15
    elif crossref_count >= 5:
        score += 12
    elif crossref_count >= 3:
        score += 9
    elif crossref_count >= 1:
        score += 5

    # Frontmatter completeness: 0-10 points
    if frontmatter_fields >= 12:
        score += 10
    elif frontmatter_fields >= 8:
        score += 7
    elif frontmatter_fields >= 5:
        score += 5
    elif frontmatter_fields >= 3:
        score += 3

    return min(score, 100)


def format_toml_string(s):
    """Escape a string for TOML. Strip newlines and control chars."""
    s = s.replace('\n', ' ').replace('\r', ' ').replace('\t', ' ')
    s = re.sub(r'\s+', ' ', s).strip()
    return s.replace('\\', '\\\\').replace('"', '\\"')


def format_toml_array(items):
    """Format a list as a TOML array string."""
    escaped = [f'"{format_toml_string(item)}"' for item in items]
    return '[' + ', '.join(escaped) + ']'


def build_new_fields(frontmatter, body, section, is_index):
    """Determine which fields to add and their values."""
    new_fields = []

    # Extract existing values
    title_val = extract_toml_value(frontmatter, 'title')
    title = title_val.strip('"').strip("'") if title_val else ''
    desc_val = extract_toml_value(frontmatter, 'description')
    description = desc_val.strip('"').strip("'") if desc_val else ''
    cat_val = extract_toml_value(frontmatter, 'category')
    category = cat_val.strip('"').strip("'") if cat_val else ''

    wc = count_words(body)
    sc = count_sections(body)
    xrefs = count_crossrefs(body)

    # Count existing [extra] fields
    in_extra = False
    field_count = 0
    for line in frontmatter.split('\n'):
        line = line.strip()
        if line == '[extra]':
            in_extra = True
            continue
        if in_extra and re.match(r'^[a-zA-Z_]', line) and '=' in line:
            field_count += 1

    # --- Fields to add (only if missing) ---

    # author
    if not has_field(frontmatter, 'author'):
        new_fields.append(f'author = "{AUTHOR}"')

    # reading_time
    if not has_field(frontmatter, 'reading_time'):
        minutes = max(1, round(wc / WORDS_PER_MINUTE))
        new_fields.append(f'reading_time = "{minutes} min"')

    # word_count
    if not has_field(frontmatter, 'word_count'):
        new_fields.append(f'word_count = {wc}')

    # date_created (only for non-index pages, Zola constraint)
    if not is_index and not has_field(frontmatter, 'date_created'):
        new_fields.append(f'date_created = "{TODAY}"')

    # date_modified
    if not has_field(frontmatter, 'date_modified'):
        new_fields.append(f'date_modified = "{TODAY}"')

    # keywords
    if not has_field(frontmatter, 'keywords'):
        kws = extract_keywords(title, description, body, section, category)
        if kws:
            new_fields.append(f'keywords = {format_toml_array(kws)}')

    # tags
    if not has_field(frontmatter, 'tags'):
        tags = generate_tags(title, section, category)
        if tags:
            new_fields.append(f'tags = {format_toml_array(tags)}')

    # quality_score
    if not has_field(frontmatter, 'quality_score'):
        qs = calculate_quality_score(wc, sc, xrefs, field_count + len(new_fields))
        new_fields.append(f'quality_score = {qs}')

    # see_also (cross-section links)
    if not has_field(frontmatter, 'see_also'):
        see_also = SECTION_SEE_ALSO.get(section, ["glossary", "capabilities", "architecture"])
        new_fields.append(f'see_also = {format_toml_array(see_also)}')

    # image (section default)
    if not has_field(frontmatter, 'image'):
        img = SECTION_IMAGES.get(section, "/images/og-image.png")
        new_fields.append(f'image = "{img}"')

    # image_alt
    if not has_field(frontmatter, 'image_alt'):
        alt = f"{title} - Prismatic Platform" if title else f"{section.title()} - Prismatic Platform"
        new_fields.append(f'image_alt = "{format_toml_string(alt)}"')

    return new_fields


def insert_fields_into_frontmatter(frontmatter, new_fields):
    """Insert new fields into the [extra] section of frontmatter."""
    if not new_fields:
        return frontmatter

    # Find the [extra] section
    lines = frontmatter.split('\n')
    extra_idx = -1
    for i, line in enumerate(lines):
        if line.strip() == '[extra]':
            extra_idx = i
            break

    if extra_idx == -1:
        # No [extra] section - add one at the end
        addition = '\n[extra]\n' + '\n'.join(new_fields) + '\n'
        return frontmatter.rstrip() + addition

    # Find the end of [extra] section, tracking multi-line arrays/strings
    # We need to find the last line that belongs to [extra] section
    end_idx = len(lines) - 1  # Default: end of frontmatter
    in_multiline_array = False
    bracket_depth = 0

    for i in range(extra_idx + 1, len(lines)):
        line = lines[i].strip()

        # Track multi-line array brackets
        if in_multiline_array:
            bracket_depth += line.count('[') - line.count(']')
            if bracket_depth <= 0:
                in_multiline_array = False
            continue

        # Check if a new TOML section starts (not an array value)
        if line.startswith('[') and not line.startswith('[[') and '=' not in line and ']' in line:
            end_idx = i - 1
            break

        # Check if this line starts a multi-line array
        if '=' in line and '[' in line:
            # Count brackets - if unbalanced, it's multi-line
            after_eq = line.split('=', 1)[1]
            open_count = after_eq.count('[')
            close_count = after_eq.count(']')
            if open_count > close_count:
                in_multiline_array = True
                bracket_depth = open_count - close_count

    # Find the last non-empty line in [extra] section (for indentation detection)
    last_field_idx = end_idx
    for i in range(end_idx, extra_idx, -1):
        if lines[i].strip():
            last_field_idx = i
            break

    # Detect indentation from existing fields
    indent = ''
    for i in range(extra_idx + 1, last_field_idx + 1):
        if lines[i].strip() and '=' in lines[i]:
            indent_match = re.match(r'^(\s*)', lines[i])
            if indent_match:
                indent = indent_match.group(1)
            break

    new_lines = [indent + field for field in new_fields]
    lines[last_field_idx + 1:last_field_idx + 1] = new_lines

    return '\n'.join(lines)


def process_file(filepath, dry_run=False, verbose=False):
    """Process a single markdown file."""
    rel_path = os.path.relpath(filepath, CONTENT_DIR)
    parts = rel_path.split('/')
    section = parts[0] if len(parts) > 1 else 'root'

    frontmatter, body, is_index = parse_file(filepath)

    if not frontmatter:
        if verbose:
            print(f"  SKIP (no frontmatter): {rel_path}")
        return 0

    new_fields = build_new_fields(frontmatter, body, section, is_index)

    if not new_fields:
        if verbose:
            print(f"  OK (complete): {rel_path}")
        return 0

    if verbose:
        print(f"  ENHANCE ({len(new_fields)} fields): {rel_path}")
        for f in new_fields:
            print(f"    + {f}")

    if dry_run:
        return len(new_fields)

    # Apply changes
    new_frontmatter = insert_fields_into_frontmatter(frontmatter, new_fields)

    with open(filepath, 'r', errors='ignore') as f:
        content = f.read()

    # Reconstruct file
    new_content = '+++' + new_frontmatter + '+++' + body

    with open(filepath, 'w') as f:
        f.write(new_content)

    return len(new_fields)


def main():
    dry_run = '--dry-run' in sys.argv
    verbose = '--verbose' in sys.argv or '-v' in sys.argv
    section_filter = None

    for arg in sys.argv[1:]:
        if arg.startswith('--section='):
            section_filter = arg.split('=', 1)[1]

    if dry_run:
        print("=== DRY RUN MODE (no files will be modified) ===\n")

    total_files = 0
    enhanced_files = 0
    total_fields_added = 0
    section_stats = {}

    for root, dirs, files in sorted(os.walk(CONTENT_DIR)):
        for fname in sorted(files):
            if not fname.endswith('.md'):
                continue

            filepath = os.path.join(root, fname)
            rel_path = os.path.relpath(filepath, CONTENT_DIR)
            section = rel_path.split('/')[0] if '/' in rel_path else 'root'

            if section_filter and section != section_filter:
                continue

            total_files += 1
            fields_added = process_file(filepath, dry_run=dry_run, verbose=verbose)

            if fields_added > 0:
                enhanced_files += 1
                total_fields_added += fields_added

            if section not in section_stats:
                section_stats[section] = {'total': 0, 'enhanced': 0, 'fields': 0}
            section_stats[section]['total'] += 1
            if fields_added > 0:
                section_stats[section]['enhanced'] += 1
                section_stats[section]['fields'] += fields_added

    # Print summary
    print(f"\n{'=' * 60}")
    print(f"PROMO CONTENT ENHANCEMENT SUMMARY")
    print(f"{'=' * 60}")
    print(f"Total files processed:  {total_files}")
    print(f"Files enhanced:         {enhanced_files}")
    print(f"Total fields added:     {total_fields_added}")
    print(f"Mode:                   {'DRY RUN' if dry_run else 'APPLIED'}")
    print(f"\n{'Section':<20s} {'Total':>6s} {'Enhanced':>10s} {'Fields':>8s}")
    print(f"{'-' * 44}")
    for sec in sorted(section_stats.keys()):
        s = section_stats[sec]
        print(f"{sec:<20s} {s['total']:>6d} {s['enhanced']:>10d} {s['fields']:>8d}")
    print(f"{'-' * 44}")
    print(f"{'TOTAL':<20s} {total_files:>6d} {enhanced_files:>10d} {total_fields_added:>8d}")


if __name__ == '__main__':
    main()
