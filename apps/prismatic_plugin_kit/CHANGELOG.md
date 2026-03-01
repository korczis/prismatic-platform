# Changelog

All notable changes to the Prismatic Plugin Kit will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Initial extraction from Prismatic Platform for open source release
- Comprehensive framework for third-party plugin development
- Standardized behaviors for type-safe plugin interfaces
- Complete plugin lifecycle management system
- Schema-based configuration validation with constraints
- Per-plugin token bucket rate limiting with automatic refill
- Development tooling including plugin generators and scaffolding
- Production infrastructure with health monitoring and telemetry
- Contract testing framework for automated behavior compliance

### Core Behaviors
- **Plugin Behavior** - Base plugin lifecycle interface with comprehensive contracts
- **Source Behavior** - Specialized behavior for data source plugins with search capabilities
- **Validation Behavior** - Framework for data validation plugins (planned)
- **Analysis Behavior** - Framework for data analysis plugins (planned)
- **Export Behavior** - Framework for data export plugins (planned)

### Infrastructure Components
- **PluginManager** - Complete plugin orchestration with registration and lifecycle management
- **ConfigValidator** - Schema-based configuration validation with detailed error messages
- **RateLimiter** - High-performance per-plugin rate limiting with ETS backend
- **PluginResult** - Standardized result format with validation and serialization
- **Health Monitoring** - Built-in health checks and failure detection

### Development Tools
- **Plugin Generator** - Command-line scaffolding tool for all plugin types
- **Plugin Templates** - Type-specific code generation with complete implementations
- **Module Naming** - Consistent naming conventions and file path generation
- **Contract Testing** - Automated behavior compliance validation framework

### Features
- **Type Safety** - Comprehensive @spec definitions throughout the framework
- **Error Handling** - Structured error patterns with detailed messages
- **Performance** - ETS-based registries optimized for high-throughput operations
- **Monitoring** - Built-in telemetry events and health checking capabilities
- **Testing** - Property-based contract testing with automated test generation
- **Documentation** - Comprehensive guides, examples, and API documentation

### Plugin Generator
- **Command Line Interface** - `mix prismatic.gen.plugin PluginName --type source`
- **Multiple Plugin Types** - Support for source, validation, analysis, and export plugins
- **Configurable Templates** - Author, license, and module naming customization
- **Complete Scaffolding** - Generates plugin module, tests, and usage examples
- **Intelligent Naming** - Automatic module name and file path generation

### Configuration Schema
- **Type System** - Support for string, integer, boolean, atom types with constraints
- **Validation Rules** - Required fields, defaults, min/max values, regex patterns, enums
- **Error Messages** - Field-level validation with detailed error descriptions
- **Extensibility** - Framework for custom validation rules and type definitions

### Rate Limiting
- **Token Bucket Algorithm** - Industry-standard rate limiting with burst support
- **Per-Plugin Limits** - Individual rate limiting configuration for each plugin
- **Automatic Refill** - Background GenServer for token bucket replenishment
- **Graceful Degradation** - Returns `:rate_limited` status instead of crashing
- **Wait Support** - Optional waiting for rate limit availability with timeout

### Testing Framework
- **Contract Tests** - Automated validation of behavior compliance
- **Property-Based Testing** - Edge case validation with random data generation
- **Concurrent Testing** - Multi-threaded execution safety validation
- **Configuration Testing** - Validation of plugin configuration schemas
- **Result Format Testing** - Verification of standardized result structures

## [0.1.0] - 2026-03-01

### Added
- Initial release
- Core plugin framework
- Basic behavior definitions
- Plugin generator and scaffolding tools
- Documentation and examples