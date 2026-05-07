---
"name": "promo-ops"
"description": "Promo site operations - content enhancement, build, deploy, and maintenance workflows"
"argument-hint": "[OPERATION] [--section=agents|apps|architecture] [--mode=enhance|build|deploy|fix]"
"allowed-tools": "Task, Bash, Grep, Glob, Read, Edit, Write"
"version": "1.0.0"
"category": "promo-site-management"
"classification": "PUBLIC SITE OPERATIONS"
"operational-authority": "Promo Site Coordination"
"mission-type": "Content Enhancement & Site Maintenance"
"auto-routing": "PROMO CONTENT SPECIALIST"
"output": "ENHANCED CONTENT + BUILD REPORT + DEPLOYMENT STATUS"
"requires-user-input": "false"
"interactive": "optional"
"estimated-duration": "2-15 minutes (depends on operation)"
"success-metrics": "Site builds successfully, content meets quality standards, deployment successful"
"quality-gates": "Zola build validation, TailwindCSS rebuild, link verification"
---

**Supreme Command Note**: PROMO-OPS is designed for efficient management of the Prismatic Platform's public promotional site (https://korczis.github.io/prismatic-promo). It handles the unique challenges of managing 1,052+ markdown files across 12 sections with academic quality standards.

## Core Operations

### Content Enhancement
**Quality-Driven Content Improvement**:
```bash
# Enhance all content to academic standards
/promo-ops enhance

# Target specific section
/promo-ops enhance --section=agents

# Quality analysis only (no changes)
/promo-ops enhance --mode=analyze --section=architecture
```

**Agent Coordination**:
- `promo-content-enhancer` - Academic content improvement
- `zola-build-specialist` - Site generation and validation
- `tailwindcss-specialist` - Styling and responsive design
- `content-quality-guardian` - Quality standards enforcement

### Build & Deploy Operations
```bash
# Full build and deploy pipeline
/promo-ops deploy

# Build only (no deployment)
/promo-ops build --verify-links

# Emergency fix deployment
/promo-ops fix "sidebar positioning" --deploy
```

## Usage Examples

### Content Enhancement Workflow
```bash
/promo-ops enhance --section=agents --mode=academic
```

**Expected Process**:
1. **Analysis Phase** - Scan 427 agent files for quality metrics
2. **Enhancement Phase** - Improve content to meet 75/100 threshold
3. **Validation Phase** - Verify academic quality standards
4. **Build Verification** - Ensure Zola builds successfully

**Expected Output**:
```markdown
# 📚 Promo Content Enhancement Complete

## 📊 Enhancement Results
- **Section**: agents (427 files)
- **Quality Threshold**: 75/100 (academic standard)
- **Files Enhanced**: 156/427 (36.5%)
- **Quality Improvement**: 68.2/100 → 78.9/100 (+10.7 ✅)

## ✅ Enhanced Files
- agents/archer-supreme.md: 45/100 → 82/100 (+37 ✅)
- agents/quality-guardian-supreme.md: 62/100 → 89/100 (+27 ✅)
- agents/osint-intelligence-commander.md: 71/100 → 85/100 (+14 ✅)
- [153 more files enhanced...]

## 🎯 Quality Metrics Achieved
- **Word Count**: 1,500+ words per file ✅
- **Section Structure**: 8+ sections per file ✅
- **Frontmatter Rich**: 5+ extra keys per file ✅
- **Cross-References**: 3+ internal links per file ✅

## 🔧 Build Verification
- Zola Build: ✅ 1,823 pages generated (32.4s)
- TailwindCSS: ✅ Styles rebuilt and minified
- Link Verification: ✅ All internal links valid
- Template Validation: ✅ All 15 templates consistent
```

### Sidebar Fix Operation
```bash
/promo-ops fix "sidebar positioning across all templates"
```

**Intelligent Problem Detection**:
- Analyzes all 15+ section list templates
- Identifies inconsistent sidebar placement patterns
- Applies consistent fix across all templates
- Rebuilds TailwindCSS and validates

**Expected Fix Pattern**:
```html
<!-- BEFORE (Broken) -->
<div class="lg:col-span-3">
    <!-- main content -->
    {{ sidebar::full_sidebar(current_path=current_path) }} ← WRONG!
</div>

<!-- AFTER (Fixed) -->
<div class="lg:col-span-3">
    <!-- main content -->
</div>
<div class="hidden lg:block space-y-6">
    {{ sidebar::full_sidebar(current_path=current_path) }} ← CORRECT!
</div>
```

### Build and Deploy Pipeline
```bash
/promo-ops deploy --target=github-pages
```

**Complete Pipeline**:
1. **Pre-Build Checks** - Content validation, link verification
2. **TailwindCSS Rebuild** - Ensure all styles are current
3. **Zola Build** - Generate static site (1,823 pages)
4. **Quality Assurance** - Validate build output
5. **GitHub Deployment** - Push to prismatic-promo repository
6. **Verification** - Confirm deployment success

## Section-Specific Operations

### Agents Section (427 files)
```bash
/promo-ops enhance --section=agents --focus=technical-depth
```
**Specialization**: Technical accuracy, agent capability descriptions, AIAD compliance

### Architecture Section (13 files)
```bash
/promo-ops enhance --section=architecture --focus=academic-quality
```
**Specialization**: Academic writing standards, technical diagrams, system design

### Apps Section (88 files)
```bash
/promo-ops enhance --section=apps --focus=feature-completeness
```
**Specialization**: Feature documentation, API references, usage examples

### OSINT Section (106 files)
```bash
/promo-ops enhance --section=osint --focus=intelligence-accuracy
```
**Specialization**: Intelligence methodology, source validation, operational security

## Advanced Features

### Quality Analytics Dashboard
```bash
/promo-ops analytics --timeframe=30-days
```
**Output**: Quality trends, enhancement success rates, build performance metrics

### Content Gap Analysis
```bash
/promo-ops analyze --operation=content-gaps --section=all
```
**Result**: Identifies missing content, incomplete sections, broken references

### Template Consistency Enforcement
```bash
/promo-ops validate --operation=template-consistency
```
**Process**: Validates all 15 section templates against reference patterns

## Build System Integration

### Zola Configuration Management
- **Version Compatibility**: Local Zola 0.22.1, CI Zola 0.19.2
- **Content Structure**: 12 sections, 1,052 files, academic quality standards
- **Template System**: 15 section templates with consistent patterns

### TailwindCSS Integration
```bash
# CRITICAL: Must rebuild after template changes
cd sites/promo && npx tailwindcss -i static/css/tailwind-input.css -o static/css/tailwind.css --minify
```

### Link Validation System
- **Internal Links**: `@/path/file.md` validation (Zola build dependency)
- **Cross-References**: Section-to-section link verification
- **Broken Link Detection**: Automatic identification and repair

## Deployment Targets

### GitHub Pages (Primary)
```bash
/promo-ops deploy --target=github-pages --repo=korczis/prismatic-promo
```
**Process**:
1. Fresh clone to `/private/tmp/prismatic-promo-fresh`
2. Build site with Zola
3. Git initialization and remote setup
4. Push to GitHub Pages

### GitLab Pages (Mirror)
```bash
/promo-ops deploy --target=gitlab-pages
```
**Process**: Automatic GitLab CI/CD pipeline deployment

## Error Handling & Recovery

### Common Issues Resolution
| Issue | Detection | Auto-Fix |
|-------|-----------|----------|
| **Broken Internal Links** | Zola build failure | Link target correction |
| **Missing TailwindCSS Classes** | Invisible content | CSS rebuild |
| **Template Inconsistency** | Sidebar positioning | Pattern standardization |
| **Content Quality Drop** | Quality score < 75/100 | Content enhancement |

### Build Recovery
```bash
# Emergency build recovery
/promo-ops fix --emergency-mode --rebuild-all
```
**Result**: Complete rebuild from scratch with all validations

## Performance Optimization

### Build Performance
- **Full Build Time**: ~30-35 seconds (1,823 pages)
- **Incremental Builds**: 5-10 seconds (changed pages only)
- **TailwindCSS Rebuild**: 2-3 seconds
- **Deploy Time**: 1-2 minutes (GitHub Pages)

### Content Processing
- **Enhancement Speed**: ~50-100 files per minute
- **Quality Analysis**: ~200 files per minute
- **Link Verification**: ~500 links per minute

## Integration with Platform Systems

### Quality DNA Integration
- Track content quality trends over time
- Cross-section quality comparison
- Enhancement success rate monitoring

### GitLab Integration
- Automatic issue creation for content tasks
- Deployment status tracking
- Quality regression alerts

### AIAD Agent Coordination
- Content enhancement agents
- Build specialist agents
- Deployment coordination agents

## Security & Content Policies

### Content Security
- **No Source Code**: Only public marketing content
- **No Secrets**: All content is public-facing
- **Separate Repository**: Complete isolation from main platform

### Quality Standards
- **Academic Quality**: 1,500+ words, 8+ sections, rich frontmatter
- **Technical Accuracy**: Verified against platform capabilities
- **Consistency**: Uniform formatting and structure across sections

## Tips for Maximum Efficiency

1. **Batch Operations**: Use section-level operations for efficiency
2. **Quality First**: Run enhancement before build/deploy
3. **Incremental Builds**: Use for quick iterations
4. **Monitor Performance**: Watch build times for optimization opportunities
5. **Template Changes**: Always rebuild TailwindCSS after template modifications

**Promo-Ops Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2026-02-17
**Integration**: Zola Static Site Generator, TailwindCSS, GitHub Pages, Quality DNA

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
