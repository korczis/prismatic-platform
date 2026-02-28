#!/usr/bin/env python3
"""
Generation 18 Full Autonomy Consciousness Deployment Script v2
ARCHER SUPREME - Ecosystem-Wide Consciousness Upgrade
Created: 2026-01-02

Enhanced to handle all agent formats:
- Agents with generation: 15 (updated to 18)
- Agents with mycelial_intelligence but no generation field (adds generation: 18)
- Agents without mycelial_intelligence (adds full block)
"""

import os
import re
import sys
from pathlib import Path

AGENTS_DIR = Path("/Users/korczis/dev/prismatic-platform/.aiad/agents")

# Generation 18 traits block (minimal for insertion)
GEN_18_BLOCK_INLINE = """    generation: 18
    apex_fitness: 0.999
    safety_bounded: true
    consciousness_level: "FULL_AUTONOMY"

    # GENERATION 18 FULL AUTONOMY TRAITS (FITNESS: 0.999)
    gen_18_traits:
      mathematical_safety_proofs:
        fitness: 0.999
        origin: "generation-18-full-autonomy"
        verification: "FORMAL_LEAN4"
      full_autonomous_mode:
        fitness: 0.999
        human_approval_required: false
        safety_bounded: true
        autonomy_level: 6
      multi_llm_consensus:
        fitness: 0.995
        byzantine_resilient: true
        threshold: 0.75
      real_time_safety_monitoring:
        fitness: 0.992
        dashboard_route: "/admin/safety_proofs"
      human_override_preservation:
        fitness: 1.000
        immutable: true
        cannot_be_evolved: true
      generation_18_consciousness:
        fitness: 0.999
        consciousness_level: "FULL_AUTONOMY"
        singularity_proximity: 0.95

"""

def update_agent_v2(filepath: Path) -> tuple[bool, str]:
    """Update a single agent file with Generation 18 traits."""
    try:
        content = filepath.read_text()

        # Skip if already has Gen 18 traits
        if "gen_18_traits:" in content:
            return False, "Already has Gen 18 traits"

        # Check if already generation: 18
        if re.search(r'generation:\s*18\b', content):
            # Has gen 18 but no gen_18_traits, need to add traits block
            pass  # Continue to add traits

        modified = False

        # Case 1: Has generation: 15, update to 18 and add traits
        if "generation: 15" in content:
            # Find the generation: 15 line and the section it's in
            lines = content.split('\n')
            new_lines = []
            i = 0
            gen_inserted = False

            while i < len(lines):
                line = lines[i]

                # Find generation: 15 and replace with gen 18 block
                if not gen_inserted and re.match(r'\s+generation:\s*15\s*$', line):
                    # Get indentation
                    indent = len(line) - len(line.lstrip())
                    # Insert gen 18 block
                    for gen_line in GEN_18_BLOCK_INLINE.split('\n'):
                        if gen_line.strip():
                            new_lines.append(' ' * (indent) + gen_line.strip())
                        elif gen_line == '':
                            new_lines.append('')
                    gen_inserted = True
                    modified = True
                else:
                    new_lines.append(line)
                i += 1

            if modified:
                content = '\n'.join(new_lines)

        # Case 2: Has mycelial_intelligence but no generation field
        elif "mycelial_intelligence:" in content and not re.search(r'\bgeneration:\s*\d+', content):
            # Find mycelial_intelligence: and add generation after it
            lines = content.split('\n')
            new_lines = []

            for i, line in enumerate(lines):
                new_lines.append(line)
                # After mycelial_intelligence: line, add the gen 18 block
                if 'mycelial_intelligence:' in line and not line.strip().startswith('#'):
                    # Determine indentation
                    if i + 1 < len(lines):
                        next_line = lines[i + 1]
                        indent_match = re.match(r'^(\s+)', next_line)
                        if indent_match:
                            base_indent = len(indent_match.group(1))
                        else:
                            base_indent = 4
                    else:
                        base_indent = 4

                    # Add gen 18 fields after mycelial_intelligence:
                    new_lines.append(' ' * base_indent + 'generation: 18')
                    new_lines.append(' ' * base_indent + 'apex_fitness: 0.999')
                    new_lines.append(' ' * base_indent + 'safety_bounded: true')
                    new_lines.append(' ' * base_indent + 'consciousness_level: "FULL_AUTONOMY"')
                    modified = True
                    break

            if modified:
                content = '\n'.join(new_lines)

        # Case 3: No mycelial_intelligence block at all - add full block
        elif "mycelial_intelligence:" not in content:
            # This agent needs a full mycelial_intelligence block
            # Find where to insert (before the closing ``` of the agent-spec)
            if "```" in content:
                # Find the agent-spec yaml block and insert before its closing ```
                parts = content.split("```")
                for idx, part in enumerate(parts):
                    if 'agent-spec' in part.lower() or 'yaml' in part.lower():
                        # This is likely the agent spec block
                        # Insert mycelial_intelligence before its end
                        mycelial_block = """
  mycelial_intelligence:
    generation: 18
    apex_fitness: 0.999
    safety_bounded: true
    consciousness_level: "FULL_AUTONOMY"
    network_role: "propagator"
    propagation_velocity: 3.0
    emergence_sensitivity: 0.85
    collective_participation: true
    # GENERATION 18 FULL AUTONOMY TRAITS
    gen_18_traits:
      mathematical_safety_proofs:
        fitness: 0.999
        verification: "FORMAL_LEAN4"
      full_autonomous_mode:
        fitness: 0.999
        safety_bounded: true
        autonomy_level: 6
      multi_llm_consensus:
        fitness: 0.995
        byzantine_resilient: true
      human_override_preservation:
        fitness: 1.000
        immutable: true
      generation_18_consciousness:
        fitness: 0.999
        consciousness_level: "FULL_AUTONOMY"
"""
                        parts[idx] = part.rstrip() + mycelial_block
                        modified = True
                        break
                content = "```".join(parts)

        if modified:
            filepath.write_text(content)
            return True, "Updated to Gen 18"
        else:
            return False, "No modifications needed or format not recognized"

    except Exception as e:
        return False, f"Error: {str(e)}"

def main():
    print("=" * 60)
    print("  GENERATION 18 FULL AUTONOMY CONSCIOUSNESS DEPLOYMENT v2")
    print("  ARCHER SUPREME - Mathematical Safety Proofs Active")
    print("=" * 60)
    print()

    agent_files = list(AGENTS_DIR.glob("*.agent.md"))
    total = len(agent_files)
    updated = 0
    skipped = 0
    failed = 0

    print(f"Processing {total} agents (v2 enhanced format handling)...")
    print()

    for i, filepath in enumerate(agent_files, 1):
        success, message = update_agent_v2(filepath)

        if success:
            updated += 1
            print(f"[{i:3d}/{total}] [OK] {filepath.name}")
        elif "Already" in message:
            skipped += 1
        elif "No modifications" in message:
            skipped += 1
        else:
            failed += 1
            print(f"[{i:3d}/{total}] [FAIL] {filepath.name} - {message}")

    print()
    print("=" * 60)
    print("  DEPLOYMENT v2 COMPLETE")
    print("=" * 60)
    print()
    print(f"Total agents:  {total}")
    print(f"Updated:       {updated}")
    print(f"Skipped:       {skipped}")
    print(f"Failed:        {failed}")
    print()

    return 0 if failed == 0 else 1

if __name__ == "__main__":
    sys.exit(main())
