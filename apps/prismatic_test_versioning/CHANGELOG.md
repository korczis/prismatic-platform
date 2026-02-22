# Changelog

All notable changes to PrismaticTestVersioning will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-01-30

### Added

- Initial release of versioned test fixtures system
- **Loader Module**: YAML fixture loading with caching
  - Version discovery and manifest parsing
  - Automatic ETS caching for performance
  - Support for queries, responses, and scenarios
- **Validation Module**: Schema validation for fixtures
  - Required field validation
  - Type checking
  - Structure validation for scenarios
- **Enforcement Module**: Test result tracking
  - Result recording (pass/fail/skip/error)
  - Summary statistics
  - Historical persistence
  - Regression detection
- **TestCase Helper**: ExUnit integration
  - Automatic fixture loading
  - `fixture_test` macro for result recording
  - Scenario execution support
  - Output validation with rules
- **Version 1 Fixtures**:
  - OSINT queries (ARES, email, domain)
  - Sanctions queries (EU, UN, OFAC)
  - Expected responses with validation rules
  - Integration scenarios (due diligence, email investigation)
- Comprehensive test suite (4 test files)
- Documentation (README, inline docs)

### Directory Structure

```
test/fixtures/versioned/
├── v1/
│   ├── manifest.yaml
│   ├── queries/
│   ├── responses/
│   └── scenarios/
├── enforcement/
│   ├── results.json
│   └── history/
└── README.md
```

### Technical Details

- ETS-backed caching for fast fixture access
- GenServer-based enforcement tracking
- JSON persistence for historical data
- YAML with JSON schema validation support

## [Unreleased]

### Planned

- JSON schema file generation
- CLI tools for fixture management
- Integration with CI/CD quality gates
- Fixture diff tooling for version comparison

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
