#!/usr/bin/env python3
"""
Prismatic Promo Site Cross-Reference Enhancer

Scans all promo site content files and adds contextual links to glossary,
capabilities, agents, apps, and architecture pages.

Strategy:
- Only link FIRST occurrence of each term per file (avoid over-linking)
- Never link inside frontmatter (+++...+++ blocks)
- Never link inside code blocks (```...```)
- Never link terms that are already linked (inside [...](...)  patterns)
- Never link inside headings (## lines)
- Never link inside table header separator lines (|---|)
- Preserve exact file content outside of link additions
- Case-insensitive matching with proper display casing
"""

import os
import re
import sys
import json
from pathlib import Path
from collections import defaultdict

PROMO_DIR = Path("/Users/korczis/dev/prismatic-platform/sites/promo/content")

# Build term -> link mapping
# Format: { "display_term": "@/section/slug.md" }
# We'll match case-insensitively but preserve display casing

def build_glossary_terms():
    """Build mapping of glossary terms to their link targets."""
    glossary_dir = PROMO_DIR / "glossary"
    terms = {}

    # Manual high-value term mappings (term -> slug)
    # These map common text patterns to their glossary file
    manual_mappings = {
        # Core platform concepts
        "AIAD": "aiad",
        "Trinity Gate": "trinity-gate",
        "NO MERCY, NO DOUBTS": "no-mercy-no-doubts",
        "NO MERCY": "no-mercy",
        "NO DOUBTS": "no-doubts",
        "NABLA Infinity": "nabla-infinity",
        "NM/ND": "nm-nd",
        "Quality DNA": "quality-dna",
        "Quality Floor Guardian": "quality-floor-guardian",
        "Quality Gates": "quality-gates",
        "Quality Debt": "quality-debt",
        "QDP": "qdp",
        "QEVE": "qeve",
        "SEADF": "seadf",
        "Archer Supreme": "archer-supreme",
        "Supreme Commander": "supreme-commander",
        "Strategic Command": "strategic-command",
        "Tactical Execution": "tactical-execution",
        "GARDEN": "garden",
        # "Sparkline" removed: product retired, glossary/sparkline.md deleted;
        # build_glossary_terms() would only warn and skip it, but a dead mapping
        # here is a trap for the next person who copies this dict.
        "Mycelial Network": "mycelial-network",
        "Blackboard": "blackboard",
        "3NL": "three-nl",
        "Epistemic Pipeline": "epistemic-pipeline",
        "Epistemic Robustness": "epistemic-robustness",
        "Belief Graph": "belief-graph",
        "Consciousness Traits": "consciousness-traits",
        "Fitness Score": "fitness-score",
        "Violation Protocol": "violation-protocol",
        "Session Discipline": "session-discipline",
        "Clean Run": "clean-run",
        "Zero-Warning Policy": "zero-warning-policy",
        "Cascade Pattern": "cascade-pattern",

        # Elixir/OTP
        "Elixir": "elixir",
        "OTP": "otp",
        "BEAM": "beam",
        "GenServer": "genserver",
        "GenStage": "genstage",
        "Supervision Tree": "supervision-tree",
        "Supervisor": "supervisor",
        "Dynamic Supervisor": "dynamic-supervisor",
        "Ecto": "ecto",
        "Phoenix": "phoenix",
        "LiveView": "liveview",
        "Phoenix LiveView": "phoenix-liveview",
        "ETS": "ets",
        "Mnesia": "mnesia",
        "Broadway": "broadway",
        "Mix": "mix",
        "Mix Task": "mix-task",
        "ExUnit": "exunit",
        "Dialyzer": "dialyzer",
        "Credo": "credo",
        "Typespec": "typespec",
        "Behaviour": "behaviour",
        "Protocol": "protocol",
        "Macro": "macro",
        "Comprehension": "comprehension",
        "Pattern Matching": "pattern-matching",
        "Pipe Operator": "pipe-operator",
        "Plug": "plug",
        "Channel": "channel",
        "PubSub": "pubsub",
        "Hot Code Reload": "hot-code-reload",
        "Let It Crash": "let-it-crash",
        "Process Isolation": "process-isolation",
        "Message Passing": "message-passing",
        "Immutability": "immutability",
        "Pure Function": "pure-function",
        "Backpressure": "backpressure",
        "Hex": "hex",
        "Release": "release",
        "Umbrella Application": "umbrella-application",
        "GenStatem": "gen-statem",
        "Task Module": "task-module",
        "Registry": "registry-otp",

        # Infrastructure & DevOps
        "Docker": "docker",
        "Fly.io": "fly-io",
        "GitLab CI": "gitlab-ci",
        "GitOps": "gitops",
        "Git Trees": "git-trees",
        "Redis": "redis",
        "PostgreSQL": "postgresql",
        "KuzuDB": "kuzudb",
        "DuckDB": "duckdb",
        "Meilisearch": "meilisearch",
        "TimescaleDB": "timescaledb",
        "Ollama": "ollama",
        "TailwindCSS": "tailwindcss",
        "Flowbite": "flowbite",
        "WebSocket": "websocket",
        "GraphQL": "graphql",
        "REST API": "rest-api",
        "OpenAPI": "openapi",
        "JWT": "jwt",
        "OAuth2": "oauth2",
        "TLS": "tls",

        # Architecture patterns
        "Circuit Breaker": "circuit-breaker",
        "Bulkhead Pattern": "bulkhead-pattern",
        "Saga Pattern": "saga-pattern",
        "CQRS": "cqrs",
        "Event Sourcing": "event-sourcing",
        "Domain-Driven Design": "domain-driven-design",
        "Bounded Context": "bounded-context",
        "Adapter Pattern": "adapter-pattern",
        "Sidecar Pattern": "sidecar-pattern",
        "Outbox Pattern": "outbox-pattern",
        "Retry Pattern": "retry-pattern",
        "API Gateway": "api-gateway",
        "Microservices": "microservices",
        "Distributed System": "distributed-system",
        "Distributed Tracing": "distributed-tracing",
        "Load Balancing": "load-balancing",
        "Rate Limiting": "rate-limiting",
        "Connection Pooling": "connection-pooling",
        "Feature Flag": "feature-flag",
        "Blue-Green Deployment": "blue-green-deployment",
        "Canary Release": "canary-release",
        "Chaos Engineering": "chaos-engineering",
        "Stream Processing": "stream-processing",
        "Data Pipeline": "data-pipeline",
        "ETL": "etl",
        "Idempotency": "idempotency",
        "Eventual Consistency": "eventual-consistency",
        "CAP Theorem": "cap-theorem",
        "Consensus Algorithm": "consensus-algorithm",
        "Dependency Injection": "dependency-injection",
        "Structured Logging": "structured-logging",
        "Server-Sent Events": "server-sent-events",

        # Security & Intelligence
        "OSINT": "osint",
        "EASM": "easm",
        "OWASP": "owasp",
        "RBAC": "rbac",
        "SIEM": "siem",
        "CVE": "cve",
        "NIS2": "nis2",
        "ZKB": "zkb",
        "GDPR": "gdpr",
        "SOC2": "soc2",
        "ISO 27001": "iso-27001",
        "Zero Trust": "zero-trust",
        "Attack Surface": "attack-surface",
        "Penetration Testing": "penetration-testing",
        "Vulnerability Assessment": "vulnerability-assessment",
        "DNS Enumeration": "dns-enumeration",
        "Certificate Transparency": "certificate-transparency",
        "Risk Score": "risk-score",
        "Security Rating": "security-rating",
        "Threat Intelligence": "threat-intelligence",
        "Cyber Threat Intelligence": "cyber-threat-intelligence",
        "Intelligence Fusion": "intelligence-fusion",
        "Sanctions Screening": "sanctions-screening",
        "Incident Response": "incident-response",
        "Encryption at Rest": "encryption-at-rest",
        "Compliance Framework": "compliance-framework",
        "Audit Trail": "audit-trail",
        "Shodan": "shodan",
        "Censys": "censys",
        "GreyNoise": "greynoise",
        "WHOIS": "whois",
        "Entity Resolution": "entity-resolution",
        "PVM": "pvm",
        "Hawkeye": "hawkeye",

        # AI/ML
        "RAG": "rag",
        "Embedding": "embedding",
        "Fine-Tuning": "fine-tuning",
        "Inference": "inference",
        "Prompt Engineering": "prompt-engineering",
        "Cosine Similarity": "cosine-similarity",
        "Vector Database": "vector-database",
        "Knowledge Graph": "knowledge-graph",
        "Ontology": "ontology",
        "Tokenization": "tokenization",

        # Verification
        "Lean4": "lean4",
        "Formal Verification": "formal-verification",
        "Modal Logic": "modal-logic",
        "Theorem Proving": "theorem-proving",
        "Monte Carlo Verification": "monte-carlo-verification",
        "Property-Based Testing": "property-based-testing",
        "Code Coverage": "code-coverage",
        "Regression Test": "regression-test",
        "Pre-Commit Hooks": "pre-commit-hooks",

        # Color teams
        "Red Team": "red-team",
        "Blue Team": "blue-team",
        "Purple Team": "purple-team",
        "White Team": "white-team",
        "Gray Team": "gray-team",
        "Black Team": "black-team",
        "Color Teams": "color-teams",

        # Monitoring & Observability
        "Telemetry": "telemetry",
        "Metrics": "metrics",
        "Observability": "observability",
        "Disaster Recovery": "disaster-recovery",
        "Self-Healing": "self-healing",
        "Fault Tolerance": "fault-tolerance",
        "Confidence Scoring": "confidence-scoring",
        "Confidence Threshold": "confidence-threshold",
        "Signal Plurality": "signal-plurality",
        "Contradiction Preservation": "contradiction-preservation",
        "Time Decay": "time-decay",
        "Provenance Mandatory": "provenance-mandatory",
        "Cherry Picking": "cherry-picking",

        # Platform-specific
        "Prismatic Perimeter": "prismatic-perimeter",
        "Prismatic Web": "prismatic-web",
        "Prismatic API": "prismatic-api",
        "Prismatic Agents": "prismatic-agents",
        "Prismatic Storage": "prismatic-storage",
        "Agent Registry": "agent-registry",
        "Agent Module": "agent-module",
        "Agent Tier": "agent-tier",
        "Autoevolve": "autoevolve",
        "Autoheal": "autoheal",
        "Continuous Integration": "continuous-integration",
        "Continuous Deployment": "continuous-deployment",
    }

    # Verify each mapping points to an existing file
    valid_terms = {}
    for display, slug in manual_mappings.items():
        filepath = glossary_dir / f"{slug}.md"
        if filepath.exists():
            valid_terms[display] = f"@/glossary/{slug}.md"
        else:
            print(f"  WARNING: Glossary file not found for '{display}' -> {slug}.md", file=sys.stderr)

    return valid_terms


def build_capability_terms():
    """Build mapping of capability terms to their link targets."""
    cap_dir = PROMO_DIR / "capabilities"
    terms = {}

    manual_mappings = {
        "AIAD Compliance": "aiad-compliance",
        "AIAD Standard": "aiad-standard",
        "Autonomous Self-Healing": "autonomous-self-healing",
        "Cross-Domain Flexibility": "cross-domain-flexibility",
        "Intelligence Synthesis": "intelligence-synthesis",
        "Multi-Paradigm Solving": "multi-paradigm-solving",
        "NABLA Axioms": "nabla-axioms",
        "Real-Time Monitoring": "real-time-monitoring",
        "Regression Tests": "regression-tests",
        "Telemetry Integration": "telemetry-integration",
    }

    valid_terms = {}
    for display, slug in manual_mappings.items():
        filepath = cap_dir / f"{slug}.md"
        if filepath.exists():
            valid_terms[display] = f"@/capabilities/{slug}.md"
        else:
            print(f"  WARNING: Capability file not found for '{display}' -> {slug}.md", file=sys.stderr)

    return valid_terms


def is_in_frontmatter(content, pos):
    """Check if position is inside frontmatter (+++...+++) block."""
    # Find frontmatter boundaries
    first_delim = content.find("+++")
    if first_delim == -1:
        return False
    second_delim = content.find("+++", first_delim + 3)
    if second_delim == -1:
        return False
    return first_delim <= pos <= second_delim + 3


def is_in_code_block(content, pos):
    """Check if position is inside a code block (```...```)."""
    # Find all ``` positions
    idx = 0
    in_code = False
    while idx < len(content):
        if content[idx:idx+3] == "```":
            if idx <= pos < idx + 3:
                return True
            in_code = not in_code
            idx += 3
        else:
            if idx == pos and in_code:
                return True
            idx += 1
    return False


def is_already_linked(content, pos, term_len):
    """Check if the term at this position is already inside a markdown link."""
    # Check if we're inside [...] part of a [text](url) link
    # Look backward for [ and forward for ]
    before = content[:pos]
    after = content[pos + term_len:]

    # Check if inside [...](...) - the text part
    open_bracket = before.rfind("[")
    close_bracket_before = before.rfind("]")
    if open_bracket > close_bracket_before:
        # We have an open [ before us without a closing ]
        close_bracket = after.find("]")
        if close_bracket != -1:
            after_bracket = after[close_bracket + 1:]
            if after_bracket.startswith("("):
                return True

    # Check if inside (...) part of a link
    open_paren = before.rfind("(")
    close_paren_before = before.rfind(")")
    open_bracket_for_link = before.rfind("[")
    if open_paren > close_paren_before:
        # Check if this paren follows a ]
        text_before_paren = before[:open_paren]
        if text_before_paren.rstrip().endswith("]"):
            return True

    return False


def is_on_heading_line(content, pos):
    """Check if position is on a markdown heading line."""
    line_start = content.rfind("\n", 0, pos) + 1
    line_text = content[line_start:pos]
    return line_text.lstrip().startswith("#")


def is_on_table_separator(content, pos):
    """Check if position is on a table separator line (|---|)."""
    line_start = content.rfind("\n", 0, pos) + 1
    line_end = content.find("\n", pos)
    if line_end == -1:
        line_end = len(content)
    line = content[line_start:line_end]
    return bool(re.match(r'^\s*\|[\s\-:|]+\|\s*$', line))


def get_body_content(content):
    """Return (frontmatter_end_pos, body) - content after frontmatter."""
    first = content.find("+++")
    if first == -1:
        return 0, content
    second = content.find("+++", first + 3)
    if second == -1:
        return 0, content
    return second + 3, content[second + 3:]


def find_code_block_ranges(content):
    """Find all code block ranges in content (fenced ``` and inline `)."""
    ranges = []
    idx = 0
    start = None

    while idx < len(content):
        # Fenced code blocks (```)
        if content[idx:idx+3] == "```":
            if start is None:
                start = idx
            else:
                ranges.append((start, idx + 3))
                start = None
            idx += 3
        else:
            idx += 1

    # Also find inline code spans (`...`)
    # These are single backtick delimited, NOT inside fenced blocks
    for m in re.finditer(r'`([^`\n]+)`', content):
        span_start = m.start()
        span_end = m.end()
        # Only add if not already inside a fenced block
        if not pos_in_ranges(span_start, ranges):
            ranges.append((span_start, span_end))

    return ranges


def pos_in_ranges(pos, ranges):
    """Check if position falls within any of the given ranges."""
    for start, end in ranges:
        if start <= pos < end:
            return True
    return False


def add_crossrefs(content, terms, file_path, stats):
    """Add cross-reference links to content for unlinked terms.

    Only links the FIRST occurrence of each term in the body content.
    """
    fm_end, body = get_body_content(content)
    if not body.strip():
        return content

    frontmatter = content[:fm_end]
    code_ranges = find_code_block_ranges(body)

    # Track which terms we've already linked in this file
    linked_terms = set()

    # Sort terms by length (longest first) to avoid partial matches
    sorted_terms = sorted(terms.keys(), key=len, reverse=True)

    for term in sorted_terms:
        if term in linked_terms:
            continue

        target = terms[term]

        # Don't link to self (if this file IS the glossary entry)
        file_slug = Path(file_path).stem
        target_slug = Path(target.split("/")[-1]).stem
        if file_slug == target_slug:
            continue

        # Build case-insensitive pattern that matches whole words
        # For terms with special chars, escape them
        escaped = re.escape(term)

        # For single-word terms, require word boundaries
        # For multi-word terms, use more flexible matching
        if " " in term or "," in term or "/" in term:
            pattern = re.compile(escaped, re.IGNORECASE)
        else:
            pattern = re.compile(r'\b' + escaped + r'\b', re.IGNORECASE)

        match = pattern.search(body)
        if match is None:
            continue

        pos = match.start()
        matched_text = match.group()

        # Safety checks
        if pos_in_ranges(pos, code_ranges):
            # Try finding next match outside code blocks
            search_from = match.end()
            found_valid = False
            while search_from < len(body):
                match = pattern.search(body, search_from)
                if match is None:
                    break
                pos = match.start()
                matched_text = match.group()
                if not pos_in_ranges(pos, code_ranges) and \
                   not is_already_linked(body, pos, len(matched_text)) and \
                   not is_on_heading_line(body, pos) and \
                   not is_on_table_separator(body, pos):
                    found_valid = True
                    break
                search_from = match.end()
            if not found_valid:
                continue
        elif is_already_linked(body, pos, len(matched_text)):
            continue
        elif is_on_heading_line(body, pos):
            # Try next occurrence
            search_from = match.end()
            found_valid = False
            while search_from < len(body):
                match = pattern.search(body, search_from)
                if match is None:
                    break
                pos = match.start()
                matched_text = match.group()
                if not pos_in_ranges(pos, code_ranges) and \
                   not is_already_linked(body, pos, len(matched_text)) and \
                   not is_on_heading_line(body, pos) and \
                   not is_on_table_separator(body, pos):
                    found_valid = True
                    break
                search_from = match.end()
            if not found_valid:
                continue
        elif is_on_table_separator(body, pos):
            continue

        # Perform the replacement (first valid occurrence only)
        replacement = f"[{matched_text}]({target})"
        body = body[:pos] + replacement + body[pos + len(matched_text):]
        linked_terms.add(term)

        # Update code ranges after insertion (shift everything after pos)
        shift = len(replacement) - len(matched_text)
        code_ranges = [(s + shift if s > pos else s, e + shift if e > pos else e) for s, e in code_ranges]

        stats["links_added"] += 1
        stats["terms_linked"].add(term)

    return frontmatter + body


def process_file(filepath, all_terms, dry_run=False):
    """Process a single file, adding cross-references."""
    stats = {"links_added": 0, "terms_linked": set()}

    with open(filepath, "r", encoding="utf-8") as f:
        original = f.read()

    enhanced = add_crossrefs(original, all_terms, filepath, stats)

    if enhanced != original and not dry_run:
        with open(filepath, "w", encoding="utf-8") as f:
            f.write(enhanced)

    return stats


def main():
    dry_run = "--dry-run" in sys.argv
    verbose = "--verbose" in sys.argv or "-v" in sys.argv
    section_filter = None
    for arg in sys.argv[1:]:
        if arg.startswith("--section="):
            section_filter = arg.split("=", 1)[1]

    print("=" * 60)
    print("Prismatic Promo Cross-Reference Enhancer")
    print("=" * 60)
    if dry_run:
        print("MODE: DRY RUN (no files will be modified)")
    print()

    # Build all term mappings
    print("Building term mappings...")
    glossary_terms = build_glossary_terms()
    print(f"  Glossary terms: {len(glossary_terms)}")

    capability_terms = build_capability_terms()
    print(f"  Capability terms: {len(capability_terms)}")

    # Combine all terms (capabilities take priority for display)
    all_terms = {}
    all_terms.update(glossary_terms)
    all_terms.update(capability_terms)
    print(f"  Total linkable terms: {len(all_terms)}")
    print()

    # Check for positional directory path argument
    path_filter = None
    for arg in sys.argv[1:]:
        if not arg.startswith("--") and not arg.startswith("-"):
            path_filter = arg

    # Determine which sections to process
    sections = ["faq", "glossary", "registry", "agents", "apps", "capabilities", "architecture", "commands", "osint", "technologies", "teams"]
    if section_filter:
        sections = [section_filter]
    elif path_filter:
        # Extract section name from path like "sites/promo/content/faq/"
        path_filter = path_filter.rstrip("/")
        section_name = Path(path_filter).name
        sections = [section_name]

    total_stats = {
        "files_processed": 0,
        "files_modified": 0,
        "total_links": 0,
        "terms_used": set(),
        "per_section": defaultdict(lambda: {"files": 0, "links": 0}),
    }

    for section in sections:
        section_dir = PROMO_DIR / section
        if not section_dir.exists():
            print(f"  SKIP: {section}/ (not found)")
            continue

        md_files = sorted(section_dir.glob("*.md"))
        # Include _index.md only for sections where it has rich body content
        # (faq, capabilities, architecture, registry have substantial _index.md content)
        index_sections = {"faq", "capabilities", "architecture", "registry", "glossary"}
        if section not in index_sections:
            md_files = [f for f in md_files if f.name != "_index.md"]

        print(f"Processing {section}/ ({len(md_files)} files)...")

        for filepath in md_files:
            stats = process_file(filepath, all_terms, dry_run)
            total_stats["files_processed"] += 1
            total_stats["per_section"][section]["files"] += 1

            if stats["links_added"] > 0:
                total_stats["files_modified"] += 1
                total_stats["total_links"] += stats["links_added"]
                total_stats["terms_used"].update(stats["terms_linked"])
                total_stats["per_section"][section]["links"] += stats["links_added"]

                if verbose:
                    print(f"  {filepath.name}: +{stats['links_added']} links ({', '.join(sorted(stats['terms_linked']))})")

    # Summary
    print()
    print("=" * 60)
    print("CROSS-REFERENCE ENHANCEMENT SUMMARY")
    print("=" * 60)
    print(f"Files processed:  {total_stats['files_processed']}")
    print(f"Files modified:   {total_stats['files_modified']}")
    print(f"Links added:      {total_stats['total_links']}")
    print(f"Unique terms:     {len(total_stats['terms_used'])}")
    print()

    print("Per-section breakdown:")
    for section, data in sorted(total_stats["per_section"].items()):
        print(f"  {section:20s}  {data['files']:4d} files  {data['links']:5d} links")

    print()
    if total_stats["terms_used"]:
        print("Top linked terms:")
        for term in sorted(total_stats["terms_used"]):
            print(f"  - {term} -> {all_terms.get(term, '?')}")

    if dry_run:
        print()
        print("DRY RUN COMPLETE - no files were modified")

    return 0


if __name__ == "__main__":
    sys.exit(main())
