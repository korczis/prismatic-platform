# ADR-0050: Comprehensive OSINT System for Czech Public Registries

## Status

Proposed

## Context

The system needs comprehensive Open Source Intelligence (OSINT) capabilities to aggregate data from
100+ Czech public registries and data sources. This feature will enable users to perform unified
searches across all sources with a simple, intuitive interface that accepts basic inputs (name,
address, ID) and returns comprehensive intelligence reports.

## Decision Drivers

- Need for unified access to 100+ Czech public data sources
- Requirement for standardized data access and normalization
- Need for efficient parallel data retrieval from multiple sources
- Requirement for a simple, user-friendly interface
- Importance of comprehensive data aggregation and visualization
- Need for scalable architecture that can handle gradual registry additions

## Decision

We will implement a comprehensive OSINT system based on the following architecture:

1. **Core Architecture**:
  - Behavior-based design with a common interface for all data sources
  - Coordinator pattern for managing registry interactions
  - Parallel data retrieval with circuit breaking and rate limiting
  - Standardized response formats for cross-source data aggregation
  - Registry autodiscovery mechanism for easy expansion
1. **Source Registry Implementation**:
  - Phased implementation approach starting with critical Czech registries
  - Each registry implemented as a separate module adhering to the behavior
  - Comprehensive metadata for each source including capabilities and limitations
  - Standardized error handling and response normalization
1. **User Interface**:
  - Unified search interface with simple inputs (name, address, ID)
  - LiveView-based implementation for real-time results
  - Progressive results display showing data as it arrives
  - Visual result aggregation with entity relationship visualization
  - Filtering and search refinement capabilities
1. **Data Processing**:
  - Entity deduplication and relationship inference
  - Standardized data normalization across sources
  - Support for exporting in multiple formats (PDF, CSV, JSON)
  - Caching layer for frequently accessed data
  - Result scoring and confidence metrics

## Consequences

### Positive

- Unified access to 100+ Czech public data sources through a single interface
- Standardized response formats allowing for comprehensive data aggregation
- Improved user experience with simple inputs yielding comprehensive results
- Scalable architecture allowing gradual addition of new data sources
- Real-time result display with progressive enhancement as data arrives
- Comprehensive visualization of entity relationships across data sources

### Negative

- Increased system complexity requiring careful coordination between modules
- Dependency on external services with varying availability and reliability
- Potential for rate limiting or blocking from frequently accessed sources
- Challenge of maintaining consistent data quality across diverse sources
- Significant development effort to implement all 100+ registry integrations

## Implementation Plan

1. **Phase 1** - Core Framework:
  - Define behavior and coordinator patterns
  - Implement basic data normalization and aggregation
  - Create registry autodiscovery mechanism
  - Develop circuit breaker and rate limiting
1. **Phase 2** - Critical Registries (First 25):
  - Implement Justice.cz (Business Registry)
  - Implement ARES (Registry of Economic Subjects)
  - Implement other high-priority Czech registries
  - Develop basic search interface
1. **Phase 3** - Enhanced UI and Visualization:
  - Implement LiveView-based unified search interface
  - Develop relationship visualization components
  - Create export functionality
  - Implement advanced filtering
1. **Phase 4** - Additional Registries (26-50):
  - Implement second batch of Czech registries
  - Enhance data aggregation algorithms
  - Improve entity deduplication
1. **Phase 5** - Additional Registries (51-100+):
  - Implement remaining Czech registries
  - Refine visualization and reporting
  - Add bulk search capabilities

## Technical Details

### Core Components

1. **Behavior Module**: `Sig.OSINT.Behaviour`
  - Defines the contract for all registry providers
  - Standardizes search, fetch, and metadata operations
1. **Coordinator**: `Sig.OSINT.Coordinator`
  - Manages registry discovery and registration
  - Coordinates parallel searches and aggregates results
  - Implements circuit breaking and rate limiting
1. **Registry Providers**: `Sig.OSINT.Registries.*`
  - Individual modules for each data source
  - Standardized metadata and capabilities
  - Source-specific query translation and response normalization
1. **UI Components**: `SigWeb.OSINT.*`
  - LiveView for unified search interface
  - Components for result visualization
  - Interactive filtering and refinement

### Data Flow

1. User enters simple search parameters (name, address, ID)
1. Coordinator determines which registries to query based on parameters
1. Parallel queries are dispatched to appropriate registries
1. Results are normalized and aggregated as they arrive
1. User interface updates progressively as data becomes available
1. Relationships between entities are identified and visualized
1. User can refine search, filter results, or export comprehensive report

### Extensibility

The system is designed for easy extension with new data sources:

- Registry autodiscovery finds new modules implementing the behavior
- Standardized metadata allows new sources to declare capabilities
- Coordinator automatically incorporates new sources into search operations
- UI adapts to display source-specific data within unified framework

## References

- [Czech Public Administration Registers](https://www.mvcr.cz/clanek/verejne-registry.aspx)
- [ARES Registry API Documentation](https://wwwinfo.mfcr.cz/ares/ares_xml.html.cz)
- [Justice.cz Data Access](https://justice.cz/)
- Phoenix LiveView Documentation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
