# ADR-0025: OSINT Provider Architecture for Czech Registry Integration

## Status

Accepted

## Context

The Sig platform requires extensive Open Source Intelligence (OSINT) capabilities to access and integrate data from hundreds of Czech public and commercial registries. These registries contain valuable information about businesses, individuals, properties, and government entities, but are scattered across different systems with inconsistent interfaces, data formats, and access methods.

We need an architecture that can:

1. Provide a standardized interface for accessing all Czech registries
2. Support parallel search across hundreds of data sources
3. Handle various data types (entities, documents, relationships)
4. Combine results from multiple sources with proper conflict resolution
5. Be easily extensible to accommodate new data sources
6. Support both official government registries and commercial data providers
7. Handle authorization and rate limiting for different APIs
8. Maintain proper caching and state management
9. Provide consistent error handling and recovery
10. Scale to support hundreds of providers (250+)

## Decision

We will implement a provider-based OSINT architecture with the following components:

### 1. Provider Behavior Contract

All OSINT providers will implement a standard behavior contract defined in `Sig.OSINT.Provider`:

```elixir
defmodule Sig.OSINT.Provider do
  @moduledoc """
  Behavior defining the interface for OSINT providers.
  
  This behavior standardizes how data is accessed from different OSINT sources,
  ensuring consistency across providers regardless of the underlying API or data format.
  """
  
  @doc """
  Returns metadata about the provider.
  
  ## Returns
  
  A map containing:
    * `:id` - Unique identifier for the provider (atom)
    * `:name` - Human-readable name of the provider (string)
    * `:country` - ISO country code (string)
    * `:primary` - Whether this is a primary source (boolean)
    * `:priority` - Priority level for search results (1-10)
    * `:reliability` - Reliability score (0.0-1.0)
    * `:features` - List of supported features (atoms)
  """
  @callback provider_info() :: map()
  
  @doc """
  Searches the provider for entities, documents, or relationships.
  
  ## Parameters
  
  * `query` - Search query (string or map)
  * `opts` - Search options (keyword list)
    * `:search_type` - Type of search (:all, :entity, :document, :relationship)
    * `:max_results` - Maximum number of results to return
    * Other provider-specific options
  
  ## Returns
  
  * `{:ok, results}` - List of search results
  * `{:error, reason}` - Error information
  """
  @callback search(query :: String.t() | map(), opts :: Keyword.t()) :: 
    {:ok, list()} | {:error, any()}
  
  @doc """
  Retrieves detailed information about a specific entity.
  
  ## Parameters
  
  * `id` - Entity identifier
  * `opts` - Retrieval options (keyword list)
  
  ## Returns
  
  * `{:ok, entity}` - Entity data
  * `{:error, reason}` - Error information
  """
  @callback get_entity(id :: String.t(), opts :: Keyword.t()) :: 
    {:ok, map()} | {:error, any()}
  
  @doc """
  Retrieves documents associated with an entity.
  
  ## Parameters
  
  * `entity_id` - Entity identifier
  * `opts` - Retrieval options (keyword list)
    * `:max_results` - Maximum number of documents to return
    * `:document_types` - Types of documents to retrieve
    * Other provider-specific options
  
  ## Returns
  
  * `{:ok, documents}` - List of documents
  * `{:error, reason}` - Error information
  """
  @callback get_documents(entity_id :: String.t(), opts :: Keyword.t()) :: 
    {:ok, list()} | {:error, any()}
  
  @doc """
  Retrieves relationships associated with an entity.
  
  ## Parameters
  
  * `entity_id` - Entity identifier
  * `opts` - Retrieval options (keyword list)
    * `:max_results` - Maximum number of relationships to return
    * `:relationship_types` - Types of relationships to retrieve
    * Other provider-specific options
  
  ## Returns
  
  * `{:ok, relationships}` - List of relationships
  * `{:error, reason}` - Error information
  """
  @callback get_relationships(entity_id :: String.t(), opts :: Keyword.t()) :: 
    {:ok, list()} | {:error, any()}
end
```

### 2. Provider Registry System

We will maintain a comprehensive registry of all providers in `Sig.OSINT.ProviderRegistry`, which will:

1. Define metadata for 250+ Czech OSINT providers
2. Categorize providers by type, features, and reliability
3. Support filtering and sorting providers by various criteria
4. Provide mechanisms to enable/disable providers
5. Track provider status and health

### 3. Provider Generator System

To efficiently implement the large number of providers, we'll create `Sig.OSINT.ProviderGenerator` to:

1. Generate provider modules and test files from metadata
2. Follow consistent patterns and naming conventions
3. Include proper documentation and typespecs
4. Ensure all providers adhere to the behavior contract

### 4. Search Coordinator

The `Sig.OSINT.Coordinator` will:

1. Orchestrate parallel searches across multiple providers
2. Implement different search strategies (all, any, primary_first)
3. Handle timeouts and failures gracefully
4. Merge and deduplicate results from multiple providers
5. Resolve conflicts when providers return contradictory information
6. Apply proper sorting and ranking to results

### 5. Data Structures

We'll define consistent data structures for:

1. Entities (businesses, individuals, properties)
2. Documents (registrations, filings, reports)
3. Relationships (ownership, management, associations)
4. Search queries and filters
5. Result aggregation and reporting

### 6. Complete Provider Implementation

We will implement all 250+ Czech registry providers, including but not limited to:

#### Core Business Registries
1. Justice.cz (Business Registry)
2. ARES (Administrative Registry of Economic Subjects)
3. RES (Registry of Economic Subjects)
4. Podnikatel.cz
5. ISVS (Information System of Public Administration)
6. DPH Registry (VAT Registry)
7. Registr živnostenského podnikání (Trade Licensing Register)
8. Finanční správa (Financial Administration)

#### Property and Land Registries
9. Katastr nemovitostí (Land Registry)
10. ČÚZK (Czech Office for Surveying)
11. RUIAN (Register of Territorial Identification)
12. Nahlížení do katastru (Land Registry View)
13. Územní plánování (Land Use Planning Registry)
14. Majetek státu (State Property Registry)

#### Government and Public Administration
15. Czech Statistical Office
16. Czech Trade Registry
17. Registry of Subsidies and State Aid
18. Veřejné zakázky (Public Procurement Registry)
19. Evidence skutečných majitelů (Beneficial Ownership Registry)
20. Czech National Bank Registry
21. eJustice Portal
22. Registr oznámení (Registry of Notifications)
23. Správa základních registrů (Basic Registry Administration)
24. Registr práv a povinností (Registry of Rights and Obligations)
25. Registr osob (Registry of Persons)
26. Registr obyvatel (Registry of Inhabitants)
27. Volební registry (Election Registries)
28. Centrální registr oznámení (Central Notification Registry)
29. Registr smluv (Contract Registry)
30. Národní registr poskytovatelů zdravotních služeb (National Registry of Healthcare Providers)

#### Health and Social Services
31. ÚZIS (Health Statistics Registry)
32. ČSSZ (Social Security Registry)
33. eRecept (Electronic Prescription Registry)
34. Národní zdravotnický informační systém (National Health Information System)
35. Registr zdravotnických prostředků (Medical Devices Registry)
36. Registr poskytovatelů sociálních služeb (Social Services Provider Registry)
37. VZP (Health Insurance Registry)
38. Národní registr zdravotnických pracovníků (National Registry of Healthcare Professionals)

#### Legal and Judicial
39. Insolvenční rejstřík (Insolvency Registry)
40. Exekuční rejstřík (Enforcement Registry)
41. Rejstřík trestů (Criminal Records Registry)
42. Evidence advokátů (Lawyers Registry)
43. Evidence notářů (Notaries Registry)
44. Evidence znalců a tlumočníků (Experts and Interpreters Registry)
45. Evidence exekutorů (Executors Registry)
46. Databáze rozhodnutí soudů (Court Decisions Database)
47. Evidence soudních znalců (Court Experts Registry)
48. Databáze konkurzů (Bankruptcy Database)

#### Municipal and Regional
49. Praha Municipal Registry
50. Brno Municipal Registry
51. Ostrava Municipal Registry
52. Plzeň Municipal Registry
53. Liberec Municipal Registry
54. Olomouc Municipal Registry
55. Hradec Králové Municipal Registry
56. České Budějovice Municipal Registry
57. Ústí nad Labem Municipal Registry
58. Pardubice Municipal Registry
59. Středočeský kraj (Central Bohemia Region Registry)
60. Jihočeský kraj (South Bohemia Region Registry)

#### Specialized Government Agencies
61. Czech Patent Office
62. ČTÚ (Czech Telecommunication Office)
63. ERÚ (Energy Regulatory Office)
64. SÚKL (State Institute for Drug Control)
65. ČIŽP (Czech Environmental Inspection)
66. SZPI (Czech Food Safety Authority)
67. Celní správa (Customs Administration)
68. Úřad práce (Czech Labor Office)
69. Úřad průmyslového vlastnictví (Industrial Property Office)
70. Úřad pro ochranu hospodářské soutěže (Competition Authority)
71. Český báňský úřad (Czech Mining Authority)
72. Státní pozemkový úřad (State Land Office)
73. Státní zemědělský intervenční fond (State Agricultural Intervention Fund)
74. Drážní úřad (Railway Authority)
75. Úřad pro civilní letectví (Civil Aviation Authority)

#### Financial and Insurance
76. Insurance Company Registries
77. ČNB Dohled (Czech National Bank Supervision)
78. Penzijní společnosti (Pension Companies Registry)
79. Investiční společnosti (Investment Companies Registry)
80. Platební instituce (Payment Institutions Registry)
81. Registr pojišťovacích zprostředkovatelů (Insurance Intermediaries Registry)
82. Centrální depozitář cenných papírů (Central Securities Depository)
83. Burza cenných papírů Praha (Prague Stock Exchange Registry)
84. Garanční fond obchodníků s cennými papíry (Securities Traders Guarantee Fund)
85. Fond pojištění vkladů (Deposit Insurance Fund)

#### Education and Research
86. Registr vysokých škol (Higher Education Registry)
87. Rejstřík škol a školských zařízení (Schools and Educational Facilities Registry)
88. Národní registr výzkumných organizací (National Registry of Research Organizations)
89. Evidence akreditovaných studijních programů (Accredited Study Programs Registry)
90. Adresář vědeckých pracovišť (Directory of Scientific Workplaces)
91. Centrální evidence projektů (Central Project Registry)
92. Databáze výsledků výzkumu a vývoje (R&D Results Database)
93. Rejstřík veřejných výzkumných institucí (Public Research Institutions Registry)

#### Associations and Non-profits
94. Spolkový rejstřík (Associations Registry)
95. Nadační rejstřík (Foundation Registry)
96. Evidence obecně prospěšných společností (Public Benefit Companies Registry)
97. Evidence církví a náboženských společností (Churches and Religious Societies Registry)
98. Evidence politických stran a hnutí (Political Parties and Movements Registry)
99. Evidence odborových organizací (Trade Union Organizations Registry)
100. Evidence zájmových sdružení právnických osob (Associations of Legal Entities Registry)

And another 150+ specialized registries and data sources covering various sectors including:

- Transportation and Infrastructure
- Agriculture and Forestry
- Environmental Protection
- Cultural Heritage
- Media and Broadcasting
- Sports Organizations
- Professional Associations
- Licenses and Certifications
- EU Funding Programs
- International Registries with Czech Entities
- Historical Archives
- Statistical Databases
- Commercial Business Information Providers
- Regional Development Agencies
- Professional Chambers
- Security and Defense
- Energy and Utilities
- Travel and Tourism
- Food Production and Distribution
- Construction and Real Estate

## Consequences

### Positive

1. **Standardized Access**: All Czech registries can be accessed through a consistent interface
2. **Comprehensive Coverage**: The system will integrate 250+ data sources for unprecedented data depth
3. **Parallel Processing**: Searches can be executed concurrently across multiple providers
4. **Extensibility**: New providers can be added with minimal effort
5. **Scalability**: The architecture can handle hundreds of providers efficiently
6. **Consistent Error Handling**: Failures in individual providers won't affect the overall system
7. **Improved Data Quality**: Cross-referencing data from multiple sources will improve accuracy
8. **Flexibility**: Different search strategies can be employed based on use case requirements
9. **Resource Efficiency**: Intelligent caching and rate limiting will optimize resource usage
10. **Enhanced Visualization**: Standardized data structures enable powerful visualization tools

### Negative

1. **Implementation Effort**: Creating 250+ providers requires significant development effort
2. **Maintenance Overhead**: Changes to external APIs will require ongoing maintenance
3. **Rate Limiting**: Some sources may impose API rate limits that could affect performance
4. **Data Inconsistency**: Different sources may provide conflicting information requiring resolution
5. **Legal Considerations**: Access to some registries may have legal restrictions or licensing requirements
6. **Performance Management**: Orchestrating searches across hundreds of providers requires careful performance tuning
7. **Testing Complexity**: Testing with so many external dependencies is challenging
8. **Authentication Management**: Managing credentials for many sources adds complexity

## Implementation Plan

1. **Phase 1**: Define provider behavior and coordinator architecture
2. **Phase 2**: Implement core registries (Justice.cz, ARES, RES, ISVS, DPH)
3. **Phase 3**: Develop provider generator and registry system
4. **Phase 4**: Implement first batch of providers (25)
5. **Phase 5**: Implement second batch of providers (26-50)
6. **Phase 6**: Implement third batch of providers (51-100)
7. **Phase 7**: Implement fourth batch of providers (101-150)
8. **Phase 8**: Implement fifth batch of providers (151-200)
9. **Phase 9**: Implement final batch of providers (201-250+)
10. **Phase 10**: Implement advanced features (machine learning entity matching, predictive analysis)

## Alternative Options Considered

### 1. Federated Query Model

We considered implementing a federated query system that would translate a common query language into provider-specific queries.

Pros:
- More expressive query capabilities
- Potentially more efficient for complex queries

Cons:
- Much higher implementation complexity
- Less flexibility for provider-specific features
- More difficult to extend to new providers

### 2. Data Warehouse Approach

We considered periodically importing data from all sources into a central data warehouse.

Pros:
- Faster queries once data is imported
- No dependency on external API availability
- Better analytics capabilities

Cons:
- Data freshness issues
- Much higher storage requirements
- Legal complications with data retention
- More complex ETL pipeline maintenance

### 3. API Gateway Pattern

We considered implementing an API gateway that would route requests to appropriate providers.

Pros:
- Simpler implementation per provider
- Better isolation between providers

Cons:
- Less flexibility for complex cross-provider operations
- More network overhead
- More complex deployment architecture

## References

- Czech Registry Access Laws and Regulations
- [Justice.cz API Documentation](https://or.justice.cz/ias/ui/rejstrik)
- [ARES Integration Guide](https://wwwinfo.mfcr.cz/ares/ares.html.en)
- [RES Data Specification](https://www.czso.cz/csu/res/res_publikace)
- [RUIAN Integration Standards](https://www.cuzk.cz/ruian/RUIAN.aspx)
- [European Business Registry Association Guidelines](https://ebra.be/guidelines/)
- [VIES VAT Number Validation Specification](https://ec.europa.eu/taxation_customs/vies/)
- [OpenAPI Standards](https://www.openapis.org/)
- [GraphQL Federation Specification](https://www.apollographql.com/docs/federation/)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
