#!/usr/bin/env python3
"""
Agent Frontmatter Migration Script
Migrates agent specification files to standardized frontmatter format
"""

import re
import sys
from pathlib import Path
from datetime import datetime
from typing import Dict, Optional, List

class AgentFrontmatterMigrator:
    """Migrates agent specifications to standardized frontmatter format"""

    FRONTMATTER_TEMPLATE = """---
# Core Agent Identity (REQUIRED)
agent_id: {agent_id}
agent_type: {agent_type}
version: {version}
last_updated: {last_updated}

# Hierarchy & Authority (REQUIRED)
hierarchy_level: {hierarchy_level}
command_authority: {command_authority}

# Domain Expertise (REQUIRED - At least 1 each)
primary_domains:{primary_domains}

knowledge_areas:{knowledge_areas}

# Operational Status (REQUIRED)
status: {status}

# Documentation (REQUIRED)
specification_file: {specification_file}

# Coordination (OPTIONAL){coordination}

# Additional Expertise (OPTIONAL){secondary_domains}

# Platform Integration (OPTIONAL){platform_integration}

# Quality Standards (OPTIONAL){quality_standards}
---
"""

    def __init__(self, file_path: Path):
        self.file_path = file_path.resolve()  # Resolve to absolute path
        self.content = file_path.read_text()
        self.metadata: Dict = {}

    def extract_existing_metadata(self) -> Dict:
        """Extract metadata from existing frontmatter(s)"""
        # Get relative path from project root
        try:
            project_root = Path.cwd()
            relative_path = self.file_path.relative_to(project_root)
        except ValueError:
            # If not relative to cwd, just use the path as-is
            relative_path = self.file_path

        metadata = {
            'agent_id': self.file_path.stem,
            'version': '1.0.0',
            'last_updated': datetime.now().strftime('%Y-%m-%dT%H:%M:%SZ'),
            'status': 'active',
            'specification_file': str(relative_path)
        }

        # Extract from old frontmatter blocks
        frontmatter_pattern = r'---\n(.*?)\n---'
        matches = re.findall(frontmatter_pattern, self.content, re.DOTALL)

        for match in matches:
            # Extract version
            version_match = re.search(r'version:\s*["\']?([0-9.]+)', match)
            if version_match:
                metadata['version'] = version_match.group(1)

            # Extract name/agent_id
            name_match = re.search(r'(?:name|task_agent_name):\s*(\S+)', match)
            if name_match:
                metadata['agent_id'] = name_match.group(1)

            # Extract status
            status_match = re.search(r'status:\s*["\']?(\w+)', match)
            if status_match:
                metadata['status'] = status_match.group(1)

            # Extract category for hierarchy mapping
            category_match = re.search(r'category:\s*["\']?([^"\']+)', match)
            if category_match:
                metadata['category'] = category_match.group(1)

        return metadata

    def infer_hierarchy_level(self, metadata: Dict) -> str:
        """Infer hierarchy level from filename and category"""
        path_str = str(self.file_path).lower()

        if 'meta/' in path_str or 'supreme' in path_str:
            if 'commander' in path_str or 'supreme-commander' in path_str:
                return 'L0'
            if 'coordinator' in path_str or 'command' in path_str:
                return 'L1'

        if 'coordinators/' in path_str or 'meta-coordinators/' in path_str:
            return 'L2'

        if 'specialists/' in path_str or 'domain/' in path_str:
            return 'L3'

        if 'commandos/' in path_str or 'specialists/tier-' in path_str:
            return 'L4'

        return 'L3'  # Default

    def infer_agent_type(self, metadata: Dict, hierarchy: str) -> str:
        """Infer agent type from hierarchy and path"""
        if hierarchy in ['L0', 'L1']:
            return 'meta_coordinator'
        elif hierarchy == 'L2':
            return 'strategic_coordinator'
        elif hierarchy == 'L3':
            return 'domain_specialist'
        elif hierarchy == 'L4':
            return 'tactical_specialist'
        return 'specialized_agent'

    def infer_command_authority(self, hierarchy: str) -> str:
        """Infer command authority from hierarchy level"""
        authority_map = {
            'L0': 'Supreme Command - Platform-wide strategic and tactical authority',
            'L1': 'Strategic Command - Multi-domain coordination and mission planning',
            'L2': 'Tactical Coordination - Domain coordination and task orchestration',
            'L3': 'Domain Expertise - Specialized knowledge with tactical autonomy',
            'L4': 'Tactical Execution - Focused execution within assigned domain'
        }
        return authority_map.get(hierarchy, 'Specialized domain expertise')

    def extract_domains_from_content(self, content: str) -> List[str]:
        """Extract domain expertise from content"""
        domains = []

        # Look for domain patterns
        domain_patterns = [
            r'##\s+(?:Domain|Specialization|Expertise).*?\n(.*?)(?=\n##|\Z)',
            r'primary_domains:\s*\n((?:\s+-.*\n)+)',
        ]

        for pattern in domain_patterns:
            matches = re.findall(pattern, content, re.DOTALL | re.IGNORECASE)
            for match in matches:
                # Extract list items
                items = re.findall(r'-\s+([^\n]+)', match)
                domains.extend(items)

        # Infer from filename if empty
        if not domains:
            filename = self.file_path.stem
            if 'czech' in filename:
                domains.append('czech-republic-intelligence')
            if 'legal' in filename:
                domains.append('legal-intelligence')
            if 'financial' in filename:
                domains.append('financial-intelligence')
            if 'osint' in filename:
                domains.append('osint-coordination')
            if 'storage' in filename:
                domains.append('storage-architecture')
            if 'web' in filename or 'liveview' in filename:
                domains.append('web-interface-development')
            if not domains:
                domains.append('general-platform-operations')

        return list(set(domains))[:3]  # Max 3 primary domains

    def extract_knowledge_areas(self, content: str) -> List[str]:
        """Extract knowledge areas from content"""
        knowledge = []

        # Extract from patterns
        knowledge_patterns = [
            r'knowledge_areas:\s*\n((?:\s+-.*\n)+)',
            r'##\s+Knowledge.*?\n(.*?)(?=\n##|\Z)',
        ]

        for pattern in knowledge_patterns:
            matches = re.findall(pattern, content, re.DOTALL | re.IGNORECASE)
            for match in matches:
                items = re.findall(r'-\s+([^\n]+)', match)
                knowledge.extend(items)

        # Infer from filename if empty
        if not knowledge:
            filename = self.file_path.stem.lower()
            if 'supreme' in filename or 'commander' in filename:
                knowledge.extend(['strategic-planning', 'mission-coordination', 'resource-allocation'])
            elif 'coordinator' in filename:
                knowledge.extend(['tactical-coordination', 'multi-agent-orchestration'])
            elif 'specialist' in filename:
                knowledge.extend(['domain-expertise', 'technical-implementation'])
            if not knowledge:
                knowledge.append('platform-operations')

        return list(set(knowledge))[:5]  # Max 5 knowledge areas

    def format_yaml_list(self, items: List[str], indent: int = 2) -> str:
        """Format list as YAML"""
        if not items:
            return ' []'
        return '\n' + '\n'.join(f"{' ' * indent}- {item}" for item in items)

    def extract_coordination(self, content: str) -> str:
        """Extract coordination relationships"""
        coord_lines = []

        # Extract coordinates_with
        coords_match = re.search(r'coordinates_with:\s*\n((?:\s+-.*\n)+)', content)
        if coords_match:
            items = re.findall(r'-\s+([^\n]+)', coords_match.group(1))
            if items:
                coord_lines.append('\ncoordinates_with:')
                for item in items:
                    coord_lines.append(f'\n  - {item.strip()}')

        # Extract reports_to
        reports_match = re.search(r'reports_to:\s*(\S+)', content)
        if reports_match:
            coord_lines.insert(0, f'\nreports_to: {reports_match.group(1)}')

        return ''.join(coord_lines) if coord_lines else ''

    def remove_old_frontmatter(self, content: str) -> str:
        """Remove all old frontmatter blocks"""
        # Remove all frontmatter blocks
        cleaned = re.sub(r'^---\n.*?\n---\n*', '', content, flags=re.DOTALL | re.MULTILINE)
        return cleaned.strip()

    def migrate(self) -> str:
        """Perform the migration"""
        # Extract existing metadata
        metadata = self.extract_existing_metadata()

        # Infer hierarchy and type
        hierarchy = self.infer_hierarchy_level(metadata)
        agent_type = self.infer_agent_type(metadata, hierarchy)
        command_authority = self.infer_command_authority(hierarchy)

        # Extract domains and knowledge
        primary_domains = self.extract_domains_from_content(self.content)
        knowledge_areas = self.extract_knowledge_areas(self.content)

        # Extract coordination
        coordination = self.extract_coordination(self.content)

        # Remove old frontmatter from content
        clean_content = self.remove_old_frontmatter(self.content)

        # Build new frontmatter
        frontmatter = self.FRONTMATTER_TEMPLATE.format(
            agent_id=metadata['agent_id'],
            agent_type=agent_type,
            version=metadata['version'],
            last_updated=metadata['last_updated'],
            hierarchy_level=hierarchy,
            command_authority=command_authority,
            primary_domains=self.format_yaml_list(primary_domains),
            knowledge_areas=self.format_yaml_list(knowledge_areas),
            status=metadata['status'],
            specification_file=metadata['specification_file'],
            coordination=coordination,
            secondary_domains='',  # Empty for now
            platform_integration='',  # Empty for now
            quality_standards=''  # Empty for now
        )

        # Combine frontmatter with content
        return f"{frontmatter}\n{clean_content}"

    def save_migrated(self, dry_run: bool = False) -> bool:
        """Save migrated content"""
        try:
            migrated_content = self.migrate()

            if dry_run:
                print(f"\n{'='*60}")
                print(f"WOULD MIGRATE: {self.file_path}")
                print(f"{'='*60}")
                print(migrated_content[:500])
                print("...")
                return True

            # Backup original
            backup_path = self.file_path.with_suffix('.md.backup')
            backup_path.write_text(self.content)

            # Write migrated
            self.file_path.write_text(migrated_content)

            print(f"✅ Migrated: {self.file_path.relative_to(Path.cwd())}")
            return True

        except Exception as e:
            print(f"❌ ERROR migrating {self.file_path}: {e}")
            return False


def main():
    """Main execution"""
    if len(sys.argv) < 2:
        print("Usage: python migrate_agent_frontmatter.py <file_or_directory> [--dry-run]")
        sys.exit(1)

    target = Path(sys.argv[1])
    dry_run = '--dry-run' in sys.argv

    if target.is_file():
        files = [target]
    elif target.is_dir():
        files = list(target.rglob('*.md'))
        # Filter out non-agent files
        files = [f for f in files if not f.stem.isupper() and f.stem not in ['README', '_MIGRATION_TEMPLATE']]
    else:
        print(f"Error: {target} not found")
        sys.exit(1)

    print(f"\n{'='*60}")
    print(f"Agent Frontmatter Migration")
    print(f"{'='*60}")
    print(f"Mode: {'DRY RUN' if dry_run else 'LIVE MIGRATION'}")
    print(f"Files to migrate: {len(files)}")
    print(f"{'='*60}\n")

    success_count = 0
    fail_count = 0

    for file_path in files:
        migrator = AgentFrontmatterMigrator(file_path)
        if migrator.save_migrated(dry_run=dry_run):
            success_count += 1
        else:
            fail_count += 1

    print(f"\n{'='*60}")
    print(f"Migration Summary")
    print(f"{'='*60}")
    print(f"✅ Success: {success_count}")
    print(f"❌ Failed:  {fail_count}")
    print(f"{'='*60}\n")

    if not dry_run:
        print("💾 Backups saved with .backup extension")
        print("🔍 Run validation: mix agents.validate --report")


if __name__ == '__main__':
    main()
