# 🏗️ ADR-0032: Documentation Naming Convention & ExDoc Enhancement

**Status**: Accepted  
**Date**: 2024-12-19  
**Deciders**: Architecture Team, Documentation Team  

## 🎯 Context

The project documentation lacks consistent naming conventions and visual organization, making navigation difficult and reducing professional appearance. ExDoc generation needs enhancement to provide better user experience and consistent branding across all documentation types.

Current issues:
- Inconsistent emoji usage and placement in document titles
- Mixed case conventions (some uppercase, some title case, some lowercase)
- ExDoc sidebar lacks visual organization and emoji-based categorization
- Document types (ADR, IDEA, FEATURE, REQUIREMENT) not visually distinguished
- Section headings lack consistent formatting standards

## 🔥 Decision

We establish strict naming conventions and enhanced ExDoc configuration:

### 📋 Document Title Format
**Pattern**: `{Emoji} {TYPE-NUMBER}: {Description}`

**Examples**:
- `🏗️ ADR-0032: Documentation Naming Convention & ExDoc Enhancement`
- `💡 IDEA-0014: Flipper Zero Tactical App`  
- `⭐ FEATURE-0001: Multi-Agent Chat Interface`
- `📋 REQUIREMENT-0001: Real-Time Agent Communication`

**Rules**:
- Emoji MUST be document-type specific and consistent
- TYPE-NUMBER MUST be uppercase with zero-padded numbers (4 digits)
- Description MUST use title case (first letter of each word capitalized)

### ⚡ Section Heading Format
**Pattern**: `{Emoji} {Title}`

**Examples**:
- `🎯 Overview`
- `🔥 Implementation details`
- `⚡ Technical architecture`
- `✅ Acceptance criteria`

**Rules**:
- Each section MUST start with appropriate emoji
- Title MUST use sentence case (first letter capitalized, rest lowercase)
- Emojis SHOULD indicate section purpose (🎯 overview, 🔥 core content, ⚡ technical, ✅ validation)

### 🛠️ ExDoc Configuration
- **Project Name**: `🧠 SIG - PRISMATIC MULTI-AGENT SYSTEM`
- **Section Groups**: All uppercase with emojis (`📋 CORE PROJECT`, `🏗️ ARCHITECTURE DECISION RECORDS`)
- **Custom CSS/JS**: Automatic emoji injection and formatting enforcement
- **Document Discovery**: Support for FEATURE and REQUIREMENT document types

## ⚡ Implementation

### 📊 Document Type Emojis
| Type | Emoji | Purpose |
|------|-------|---------|
| ADR | 🏗️ | Architecture Decision Records |
| IDEA | 💡 | Innovation proposals |
| FEATURE | ⭐ | Implemented capabilities |
| REQUIREMENT | 📋 | System requirements |

### 🔧 Section Emojis
| Purpose | Emoji | Usage |
|---------|-------|-------|
| Overview/Goals | 🎯 | Main objectives, summary |
| Core Content | 🔥 | Key details, implementation |
| Technical | ⚡ | Architecture, specifications |
| Process | 🛠️ | Workflows, procedures |
| Validation | ✅ | Tests, criteria, metrics |
| References | 🔗 | Links, related docs |
| Warnings/Risks | ⚠️ | Cautions, known issues |

### 📁 ExDoc Enhancements
```elixir
# Enhanced discovery functions
defp discover_feature_files(), do: Path.wildcard("docs/features/feature-*.md")
defp discover_requirement_files(), do: Path.wildcard("docs/requirements/requirement-*.md")

# Uppercase section groups
{"📋 CORE PROJECT", core_files}
{"🏗️ ARCHITECTURE DECISION RECORDS", adr_files}
{"💡 IDEAS & INNOVATION", ideas_files}
{"⭐ FEATURES & IMPLEMENTATION", feature_files}
{"📋 REQUIREMENTS & SPECIFICATIONS", requirement_files}

# Custom CSS/JS for consistent formatting
```

## ✅ Consequences

### 🎯 Positive
- **Consistent Visual Identity**: All documentation follows unified standards
- **Improved Navigation**: ExDoc sidebar clearly organized with emojis
- **Professional Appearance**: Documentation looks polished and structured
- **Type Recognition**: Document types immediately identifiable
- **Search Enhancement**: Consistent naming improves findability

### ⚠️ Negative  
- **Migration Overhead**: Existing documents need title/heading updates
- **Learning Curve**: Contributors must learn new conventions
- **Enforcement Required**: Need validation to prevent drift
- **CSS Maintenance**: Custom styling requires ongoing maintenance

### 📊 Risks
- Emoji rendering issues on some platforms
- ExDoc updates might break custom styling
- Team resistance to "bureaucratic" formatting rules

## 🛠️ Migration Plan

### ⚡ Phase 1: Foundation (Week 1)
- [x] Update ExDoc configuration with enhanced discovery and styling
- [x] Create template files for FEATURE and REQUIREMENT types
- [x] Update core documents (README.md, MVP.md) to new format
- [x] Deploy new ExDoc generation

### 🔥 Phase 2: Document Updates (Week 2)  
- [ ] Update all ADR titles to new format
- [ ] Update all IDEA documents to new format  
- [ ] Create initial FEATURE documents for implemented capabilities
- [ ] Create initial REQUIREMENT documents for core needs

### ✅ Phase 3: Validation (Week 3)
- [ ] Add naming convention validation to `mix docs.validate`
- [ ] Update PR templates to require format compliance
- [ ] Enable CI gates for naming convention enforcement
- [ ] Team training on new standards

## 📋 Enforcement

### 🔧 Automated Validation
- **Mix Task**: `mix docs.validate --naming` checks title/heading formats
- **CI Gates**: Block PRs with non-compliant documentation
- **PR Template**: Checklist requires naming convention compliance

### 📊 Manual Review
- **Architecture Team**: Reviews document structure during PR approval
- **Documentation Audits**: Monthly compliance checks
- **Template Updates**: Keep templates current with standards

## 🔗 References

- **ExDoc Documentation**: https://hexdocs.pm/ex_doc/
- **Emoji Standards**: Unicode emoji specification
- **ADR-0029**: Static Documentation Route (routing integration)
- **ADR-0030**: Ideas Documentation Integration (document discovery)

## 📊 Monitoring

- **Weekly**: Count documents violating naming convention
- **Monthly**: ExDoc generation performance and visual quality
- **Quarterly**: Team feedback on documentation navigation experience

---

**Decision Date**: 2024-12-19  
**Review Date**: 2025-03-19 (3 months)  
**Implementation Status**: ✅ Active Deployment

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
