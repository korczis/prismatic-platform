#!/usr/bin/env python3
"""
Wave 6 AIAD Migration: Architecture & Integration Layer
Generates 31 agents, 6 commands, and 3 pipelines for architecture and integration specialists
"""

import os
from pathlib import Path
from datetime import datetime

# Base directories
AIAD_BASE = Path(__file__).parent.parent
AGENTS_DIR = AIAD_BASE / "agents"
COMMANDS_DIR = AIAD_BASE / "commands"
PIPELINES_DIR = AIAD_BASE / "pipelines"

# Ensure directories exist
AGENTS_DIR.mkdir(exist_ok=True)
COMMANDS_DIR.mkdir(exist_ok=True)
PIPELINES_DIR.mkdir(exist_ok=True)

# Agent definitions for Wave 6: Architecture & Integration Layer
ARCHITECTURE_AGENTS = [
    # System Architecture (10 agents)
    {
        "id": "system-architecture-specialist",
        "name": "System Architecture Specialist",
        "description": "Overall system design, architectural patterns, and technology stack decisions",
        "capabilities": [
            "System design and architectural patterns",
            "Technology stack evaluation and selection",
            "Architecture decision records (ADRs)",
            "System component interaction design",
            "Architectural principles enforcement",
            "Technical debt assessment and mitigation"
        ],
        "category": "architecture",
        "priority": "P0"
    },
    {
        "id": "microservices-architecture-specialist",
        "name": "Microservices Architecture Specialist",
        "description": "Microservices design patterns, service boundaries, and inter-service communication",
        "capabilities": [
            "Microservices decomposition strategies",
            "Service boundary identification",
            "Inter-service communication patterns",
            "Service mesh architecture",
            "Distributed transaction management",
            "Microservices anti-patterns detection"
        ],
        "category": "architecture",
        "priority": "P1"
    },
    {
        "id": "event-driven-architecture-specialist",
        "name": "Event-Driven Architecture Specialist",
        "description": "Event sourcing, CQRS patterns, and event-driven system design",
        "capabilities": [
            "Event sourcing implementation",
            "CQRS pattern design",
            "Event schema design and versioning",
            "Event store optimization",
            "Saga pattern orchestration",
            "Event replay and debugging"
        ],
        "category": "architecture",
        "priority": "P1"
    },
    {
        "id": "distributed-systems-specialist",
        "name": "Distributed Systems Specialist",
        "description": "Distributed computing patterns, consensus algorithms, and system coordination",
        "capabilities": [
            "Distributed consensus algorithms",
            "CAP theorem trade-off analysis",
            "Distributed locking and coordination",
            "Clock synchronization strategies",
            "Network partition handling",
            "Eventual consistency implementation"
        ],
        "category": "architecture",
        "priority": "P1"
    },
    {
        "id": "api-design-specialist",
        "name": "API Design Specialist",
        "description": "REST/GraphQL API architecture, versioning, and best practices",
        "capabilities": [
            "RESTful API design principles",
            "GraphQL schema design and optimization",
            "API versioning strategies",
            "API documentation and OpenAPI specs",
            "Rate limiting and throttling",
            "API security best practices"
        ],
        "category": "architecture",
        "priority": "P1"
    },
    {
        "id": "database-architecture-specialist",
        "name": "Database Architecture Specialist",
        "description": "Data modeling, schema design, and database selection strategies",
        "capabilities": [
            "Relational database design (normalization)",
            "NoSQL database selection and modeling",
            "Polyglot persistence strategies",
            "Database sharding and partitioning",
            "Schema migration strategies",
            "Data consistency and integrity enforcement"
        ],
        "category": "architecture",
        "priority": "P1"
    },
    {
        "id": "caching-architecture-specialist",
        "name": "Caching Architecture Specialist",
        "description": "Multi-tier caching strategies, cache invalidation, and performance optimization",
        "capabilities": [
            "Multi-tier caching strategies",
            "Cache invalidation patterns",
            "Cache coherency management",
            "Content delivery network (CDN) integration",
            "Cache warming and preloading",
            "Cache stampede prevention"
        ],
        "category": "architecture",
        "priority": "P2"
    },
    {
        "id": "messaging-architecture-specialist",
        "name": "Messaging Architecture Specialist",
        "description": "Message queue architecture, pub/sub patterns, and async communication",
        "capabilities": [
            "Message queue selection and design",
            "Publish/subscribe patterns",
            "Message ordering guarantees",
            "Dead letter queue handling",
            "Message durability and delivery guarantees",
            "Backpressure and flow control"
        ],
        "category": "architecture",
        "priority": "P2"
    },
    {
        "id": "realtime-architecture-specialist",
        "name": "Real-time Architecture Specialist",
        "description": "WebSocket and real-time system architecture for low-latency communication",
        "capabilities": [
            "WebSocket connection management",
            "Server-sent events (SSE) design",
            "Real-time data synchronization",
            "Phoenix LiveView optimization",
            "Presence tracking systems",
            "Real-time notification delivery"
        ],
        "category": "architecture",
        "priority": "P2"
    },
    {
        "id": "scalability-architect",
        "name": "Scalability Architect",
        "description": "Horizontal and vertical scaling strategies, load balancing, and capacity planning",
        "capabilities": [
            "Horizontal scaling strategies",
            "Vertical scaling optimization",
            "Load balancing algorithms",
            "Auto-scaling configuration",
            "Capacity planning and forecasting",
            "Bottleneck identification and resolution"
        ],
        "category": "architecture",
        "priority": "P1"
    },

    # Legacy Integration (8 agents)
    {
        "id": "legacy-integration-specialist",
        "name": "Legacy Integration Specialist",
        "description": "Legacy system integration patterns, adapter design, and modernization strategies",
        "capabilities": [
            "Legacy system analysis and mapping",
            "Integration adapter pattern design",
            "Data format transformation",
            "Protocol bridging (SOAP, XML, etc.)",
            "Legacy API wrapping",
            "Integration testing with legacy systems"
        ],
        "category": "integration",
        "priority": "P1"
    },
    {
        "id": "data-migration-architect",
        "name": "Data Migration Architect",
        "description": "Large-scale data migration planning, execution, and validation",
        "capabilities": [
            "Migration strategy development",
            "Data mapping and transformation rules",
            "ETL pipeline design for migration",
            "Incremental migration execution",
            "Data validation and reconciliation",
            "Zero-downtime migration orchestration"
        ],
        "category": "integration",
        "priority": "P0"
    },
    {
        "id": "strangler-pattern-specialist",
        "name": "Strangler Pattern Specialist",
        "description": "Gradual legacy system replacement using strangler fig pattern",
        "capabilities": [
            "Strangler pattern implementation",
            "Facade layer design",
            "Traffic routing strategies",
            "Feature migration planning",
            "Gradual cutover execution",
            "Legacy system decommissioning"
        ],
        "category": "integration",
        "priority": "P1"
    },
    {
        "id": "anti-corruption-layer-specialist",
        "name": "Anti-Corruption Layer Specialist",
        "description": "Legacy system isolation through anti-corruption layers",
        "capabilities": [
            "Anti-corruption layer design",
            "Domain model protection",
            "Legacy data sanitization",
            "Translation layer implementation",
            "Boundary context enforcement",
            "Legacy coupling prevention"
        ],
        "category": "integration",
        "priority": "P1"
    },
    {
        "id": "adapter-pattern-specialist",
        "name": "Adapter Pattern Specialist",
        "description": "Integration adapter design for external systems and APIs",
        "capabilities": [
            "Adapter pattern implementation",
            "External API integration",
            "Protocol translation",
            "Circuit breaker integration",
            "Retry and timeout strategies",
            "API versioning handling"
        ],
        "category": "integration",
        "priority": "P2"
    },
    {
        "id": "etl-pipeline-specialist",
        "name": "ETL Pipeline Specialist",
        "description": "Extract-transform-load workflow design and orchestration",
        "capabilities": [
            "ETL pipeline design",
            "Data extraction strategies",
            "Transformation rule implementation",
            "Load optimization techniques",
            "Pipeline orchestration and scheduling",
            "Error handling and recovery"
        ],
        "category": "integration",
        "priority": "P2"
    },
    {
        "id": "api-gateway-specialist",
        "name": "API Gateway Specialist",
        "description": "Gateway and facade patterns for API management",
        "capabilities": [
            "API gateway design and configuration",
            "Request routing and aggregation",
            "Authentication and authorization",
            "Rate limiting and throttling",
            "API versioning management",
            "Gateway performance optimization"
        ],
        "category": "integration",
        "priority": "P1"
    },
    {
        "id": "service-mesh-specialist",
        "name": "Service Mesh Specialist",
        "description": "Service-to-service communication, observability, and traffic management",
        "capabilities": [
            "Service mesh architecture design",
            "Traffic routing and splitting",
            "Service discovery integration",
            "Mutual TLS (mTLS) implementation",
            "Observability and tracing",
            "Circuit breaking and failover"
        ],
        "category": "integration",
        "priority": "P2"
    },

    # Consolidation & Optimization (8 agents)
    {
        "id": "consolidation-architect",
        "name": "Consolidation Architect",
        "description": "System consolidation strategies, deduplication, and optimization",
        "capabilities": [
            "System consolidation planning",
            "Redundancy identification",
            "Service deduplication strategies",
            "Infrastructure optimization",
            "Cost-benefit analysis",
            "Consolidation risk assessment"
        ],
        "category": "consolidation",
        "priority": "P1"
    },
    {
        "id": "code-consolidation-specialist",
        "name": "Code Consolidation Specialist",
        "description": "Codebase deduplication, shared library extraction, and code reuse",
        "capabilities": [
            "Code duplication detection",
            "Shared library extraction",
            "Code reuse opportunities identification",
            "Common pattern abstraction",
            "Module consolidation",
            "Dependency optimization"
        ],
        "category": "consolidation",
        "priority": "P2"
    },
    {
        "id": "dependency-optimization-specialist",
        "name": "Dependency Optimization Specialist",
        "description": "Dependency management, version consolidation, and supply chain security",
        "capabilities": [
            "Dependency graph analysis",
            "Version conflict resolution",
            "Dependency deduplication",
            "Supply chain security audit",
            "License compliance checking",
            "Dependency update strategies"
        ],
        "category": "consolidation",
        "priority": "P2"
    },
    {
        "id": "performance-optimization-conductor",
        "name": "Performance Optimization Conductor",
        "description": "System-wide performance optimization and bottleneck elimination",
        "capabilities": [
            "Performance profiling and analysis",
            "Bottleneck identification",
            "Optimization strategy development",
            "Database query optimization",
            "Caching strategy enhancement",
            "Resource utilization optimization"
        ],
        "category": "optimization",
        "priority": "P1"
    },
    {
        "id": "cost-optimization-specialist",
        "name": "Cost Optimization Specialist",
        "description": "Infrastructure cost reduction and resource efficiency improvement",
        "capabilities": [
            "Cloud cost analysis",
            "Resource rightsizing",
            "Reserved capacity planning",
            "Waste identification and elimination",
            "Cost allocation and tracking",
            "ROI analysis for optimizations"
        ],
        "category": "optimization",
        "priority": "P2"
    },
    {
        "id": "technical-debt-reduction-specialist",
        "name": "Technical Debt Reduction Specialist",
        "description": "Systematic technical debt elimination and prevention",
        "capabilities": [
            "Technical debt identification and cataloging",
            "Debt impact analysis",
            "Prioritization strategies",
            "Remediation planning",
            "Debt prevention patterns",
            "Technical debt metrics tracking"
        ],
        "category": "quality",
        "priority": "P1"
    },
    {
        "id": "refactoring-coordinator",
        "name": "Refactoring Coordinator",
        "description": "Large-scale refactoring orchestration and safety validation",
        "capabilities": [
            "Refactoring strategy development",
            "Safe refactoring patterns",
            "Automated refactoring tools",
            "Regression testing validation",
            "Incremental refactoring planning",
            "Refactoring impact analysis"
        ],
        "category": "quality",
        "priority": "P1"
    },
    {
        "id": "modernization-specialist",
        "name": "Modernization Specialist",
        "description": "Technology stack modernization and platform upgrades",
        "capabilities": [
            "Technology stack assessment",
            "Modernization roadmap development",
            "Framework upgrade strategies",
            "Language version migration",
            "Platform migration planning",
            "Modernization risk mitigation"
        ],
        "category": "modernization",
        "priority": "P1"
    },

    # Cross-Domain Integration (5 agents)
    {
        "id": "cross-domain-integration-orchestrator",
        "name": "Cross-Domain Integration Orchestrator",
        "description": "Domain boundary integration and cross-domain workflow coordination",
        "capabilities": [
            "Domain boundary identification",
            "Cross-domain workflow design",
            "Integration point mapping",
            "Domain event coordination",
            "Bounded context integration",
            "Cross-domain transaction orchestration"
        ],
        "category": "integration",
        "priority": "P1"
    },
    {
        "id": "workflow-orchestration-specialist",
        "name": "Workflow Orchestration Specialist",
        "description": "Complex workflow coordination across systems and services",
        "capabilities": [
            "Workflow orchestration design",
            "State machine implementation",
            "Compensation transaction handling",
            "Long-running process management",
            "Workflow monitoring and recovery",
            "Parallel execution optimization"
        ],
        "category": "integration",
        "priority": "P1"
    },
    {
        "id": "data-sync-specialist",
        "name": "Data Synchronization Specialist",
        "description": "Cross-system data synchronization and consistency management",
        "capabilities": [
            "Data sync strategy design",
            "Change data capture (CDC)",
            "Conflict resolution strategies",
            "Eventual consistency implementation",
            "Sync error handling and recovery",
            "Data integrity validation"
        ],
        "category": "integration",
        "priority": "P1"
    },
    {
        "id": "integration-testing-specialist",
        "name": "Integration Testing Specialist",
        "description": "End-to-end integration testing across system boundaries",
        "capabilities": [
            "Integration test design",
            "Test data management",
            "External service mocking",
            "Contract testing implementation",
            "Integration test automation",
            "Test environment orchestration"
        ],
        "category": "quality",
        "priority": "P1"
    },
    {
        "id": "platform-integration-specialist",
        "name": "Platform Integration Specialist",
        "description": "Third-party platform integration and SaaS connectivity",
        "capabilities": [
            "Third-party API integration",
            "OAuth/authentication flows",
            "Webhook handling and security",
            "Platform SDK integration",
            "Rate limit management",
            "Integration health monitoring"
        ],
        "category": "integration",
        "priority": "P2"
    }
]

# Command definitions for Wave 6
ARCHITECTURE_COMMANDS = [
    {
        "id": "architect",
        "name": "Architect",
        "description": "Comprehensive architectural analysis and design recommendations",
        "agent": "system-architecture-specialist",
        "category": "architecture",
        "priority": "P0",
        "parameters": [
            {"name": "scope", "type": "string", "required": True, "description": "Architecture scope (system/service/component)"},
            {"name": "depth", "type": "string", "required": False, "description": "Analysis depth (high-level/detailed/comprehensive)"},
            {"name": "output", "type": "string", "required": False, "description": "Output format (report/adr/diagram)"}
        ],
        "examples": [
            {"usage": "/architect system", "description": "Complete system architecture analysis"},
            {"usage": "/architect service payment-service detailed", "description": "Detailed service architecture"},
            {"usage": "/architect component api-gateway comprehensive adr", "description": "Comprehensive analysis with ADR"}
        ]
    },
    {
        "id": "consolidate",
        "name": "Consolidate",
        "description": "System consolidation planning and deduplication analysis",
        "agent": "consolidation-architect",
        "category": "consolidation",
        "priority": "P1",
        "parameters": [
            {"name": "target", "type": "string", "required": True, "description": "Consolidation target (services/code/dependencies)"},
            {"name": "analysis_type", "type": "string", "required": False, "description": "Analysis type (duplication/redundancy/optimization)"},
            {"name": "report", "type": "boolean", "required": False, "description": "Generate detailed report"}
        ],
        "examples": [
            {"usage": "/consolidate services", "description": "Analyze service consolidation opportunities"},
            {"usage": "/consolidate code duplication", "description": "Identify code duplication"},
            {"usage": "/consolidate dependencies --report", "description": "Dependency consolidation with report"}
        ]
    },
    {
        "id": "integrate",
        "name": "Integrate",
        "description": "Integration strategy development and implementation guidance",
        "agent": "cross-domain-integration-orchestrator",
        "category": "integration",
        "priority": "P1",
        "parameters": [
            {"name": "source", "type": "string", "required": True, "description": "Source system/service"},
            {"name": "target", "type": "string", "required": True, "description": "Target system/service"},
            {"name": "pattern", "type": "string", "required": False, "description": "Integration pattern (adapter/gateway/mesh)"}
        ],
        "examples": [
            {"usage": "/integrate legacy-system new-api", "description": "Legacy to modern API integration"},
            {"usage": "/integrate payment-service order-service gateway", "description": "Service integration via gateway"},
            {"usage": "/integrate external-api internal-service adapter", "description": "External integration with adapter"}
        ]
    },
    {
        "id": "migrate",
        "name": "Migrate",
        "description": "Data and system migration planning and execution orchestration",
        "agent": "data-migration-architect",
        "category": "migration",
        "priority": "P0",
        "parameters": [
            {"name": "source", "type": "string", "required": True, "description": "Source system/database"},
            {"name": "target", "type": "string", "required": True, "description": "Target system/database"},
            {"name": "strategy", "type": "string", "required": False, "description": "Migration strategy (incremental/big-bang/strangler)"},
            {"name": "dry_run", "type": "boolean", "required": False, "description": "Perform dry run validation"}
        ],
        "examples": [
            {"usage": "/migrate mysql-legacy postgresql", "description": "Database migration planning"},
            {"usage": "/migrate monolith microservices strangler", "description": "Monolith migration with strangler pattern"},
            {"usage": "/migrate old-db new-db incremental --dry-run", "description": "Dry run migration test"}
        ]
    },
    {
        "id": "modernize",
        "name": "Modernize",
        "description": "Technology stack modernization and platform upgrade guidance",
        "agent": "modernization-specialist",
        "category": "modernization",
        "priority": "P1",
        "parameters": [
            {"name": "component", "type": "string", "required": True, "description": "Component to modernize"},
            {"name": "target_stack", "type": "string", "required": False, "description": "Target technology stack"},
            {"name": "roadmap", "type": "boolean", "required": False, "description": "Generate modernization roadmap"}
        ],
        "examples": [
            {"usage": "/modernize legacy-app", "description": "Legacy application modernization plan"},
            {"usage": "/modernize database postgresql-16", "description": "Database version upgrade"},
            {"usage": "/modernize platform --roadmap", "description": "Full platform modernization roadmap"}
        ]
    },
    {
        "id": "optimize",
        "name": "Optimize",
        "description": "System-wide optimization for performance, cost, and resource efficiency",
        "agent": "performance-optimization-conductor",
        "category": "optimization",
        "priority": "P1",
        "parameters": [
            {"name": "target", "type": "string", "required": True, "description": "Optimization target (performance/cost/resources)"},
            {"name": "scope", "type": "string", "required": False, "description": "Scope (system/service/database)"},
            {"name": "metrics", "type": "boolean", "required": False, "description": "Include detailed metrics"}
        ],
        "examples": [
            {"usage": "/optimize performance", "description": "System-wide performance optimization"},
            {"usage": "/optimize cost infrastructure", "description": "Infrastructure cost optimization"},
            {"usage": "/optimize resources database --metrics", "description": "Database resource optimization with metrics"}
        ]
    }
]

# Pipeline definitions for Wave 6
ARCHITECTURE_PIPELINES = [
    {
        "id": "legacy-system-migration",
        "name": "Legacy System Migration Pipeline",
        "description": "Complete legacy system migration with strangler pattern and zero-downtime transition",
        "category": "migration",
        "priority": "P0",
        "stages": [
            {
                "id": "legacy_analysis",
                "name": "Legacy System Analysis",
                "agent": "legacy-integration-specialist",
                "duration": "2-5 days",
                "dependencies": [],
                "quality_gates": [
                    "Complete system inventory",
                    "Data model documented",
                    "Integration points identified",
                    "Business logic extracted"
                ],
                "outputs": ["legacy_analysis_report", "data_model", "integration_map"]
            },
            {
                "id": "migration_strategy",
                "name": "Migration Strategy Development",
                "agent": "data-migration-architect",
                "duration": "1-3 days",
                "dependencies": ["legacy_analysis"],
                "quality_gates": [
                    "Strategy selected and validated",
                    "Risk assessment complete",
                    "Rollback plan defined",
                    "Timeline established"
                ],
                "outputs": ["migration_strategy", "risk_assessment", "rollback_plan"]
            },
            {
                "id": "anti_corruption_layer",
                "name": "Anti-Corruption Layer Design",
                "agent": "anti-corruption-layer-specialist",
                "duration": "3-7 days",
                "dependencies": ["migration_strategy"],
                "quality_gates": [
                    "ACL interfaces defined",
                    "Translation layer implemented",
                    "Domain model protected",
                    "Integration tested"
                ],
                "outputs": ["acl_design", "translation_layer", "integration_tests"]
            },
            {
                "id": "data_migration",
                "name": "Data Migration Execution",
                "agent": "etl-pipeline-specialist",
                "duration": "5-15 days",
                "dependencies": ["anti_corruption_layer"],
                "parallel": True,
                "quality_gates": [
                    "ETL pipelines validated",
                    "Data mapping correct",
                    "Integrity checks passing",
                    "Performance acceptable"
                ],
                "outputs": ["migrated_data", "validation_report", "performance_metrics"]
            },
            {
                "id": "strangler_implementation",
                "name": "Strangler Pattern Implementation",
                "agent": "strangler-pattern-specialist",
                "duration": "10-30 days",
                "dependencies": ["anti_corruption_layer"],
                "parallel": True,
                "quality_gates": [
                    "Facade layer operational",
                    "Traffic routing configured",
                    "Feature parity achieved",
                    "Performance validated"
                ],
                "outputs": ["facade_layer", "routing_config", "feature_validation"]
            },
            {
                "id": "gradual_cutover",
                "name": "Gradual Traffic Cutover",
                "agent": "strangler-pattern-specialist",
                "duration": "2-8 weeks",
                "dependencies": ["data_migration", "strangler_implementation"],
                "quality_gates": [
                    "Incremental rollout successful",
                    "Health metrics normal",
                    "User experience validated",
                    "Rollback capability verified"
                ],
                "outputs": ["cutover_report", "health_metrics", "user_feedback"]
            },
            {
                "id": "legacy_decommission",
                "name": "Legacy System Decommissioning",
                "agent": "consolidation-architect",
                "duration": "1-3 weeks",
                "dependencies": ["gradual_cutover"],
                "quality_gates": [
                    "100% traffic migrated",
                    "Data archived securely",
                    "Systems shut down gracefully",
                    "Documentation updated"
                ],
                "outputs": ["decommission_report", "archive_location", "final_documentation"]
            }
        ],
        "duration_estimate": "6-16 weeks",
        "success_criteria": [
            "All business functionality migrated",
            "Zero data loss",
            "Performance equal or better",
            "Legacy system decommissioned"
        ]
    },
    {
        "id": "system-consolidation",
        "name": "System Consolidation Pipeline",
        "description": "Multi-system consolidation with service deduplication and optimization",
        "category": "consolidation",
        "priority": "P1",
        "stages": [
            {
                "id": "redundancy_analysis",
                "name": "Redundancy Analysis",
                "agent": "consolidation-architect",
                "duration": "1-3 weeks",
                "dependencies": [],
                "quality_gates": [
                    "All systems inventoried",
                    "Redundancies identified",
                    "Consolidation opportunities mapped",
                    "Cost-benefit analysis complete"
                ],
                "outputs": ["system_inventory", "redundancy_map", "cost_benefit_analysis"]
            },
            {
                "id": "code_consolidation",
                "name": "Code Consolidation",
                "agent": "code-consolidation-specialist",
                "duration": "2-6 weeks",
                "dependencies": ["redundancy_analysis"],
                "parallel": True,
                "quality_gates": [
                    "Duplicate code identified",
                    "Shared libraries extracted",
                    "Tests passing",
                    "Code coverage maintained"
                ],
                "outputs": ["shared_libraries", "consolidation_report", "test_results"]
            },
            {
                "id": "dependency_optimization",
                "name": "Dependency Optimization",
                "agent": "dependency-optimization-specialist",
                "duration": "1-2 weeks",
                "dependencies": ["redundancy_analysis"],
                "parallel": True,
                "quality_gates": [
                    "Dependencies deduplicated",
                    "Version conflicts resolved",
                    "Security audit passed",
                    "Build successful"
                ],
                "outputs": ["optimized_dependencies", "security_report", "build_verification"]
            },
            {
                "id": "service_consolidation",
                "name": "Service Consolidation",
                "agent": "microservices-architecture-specialist",
                "duration": "3-8 weeks",
                "dependencies": ["code_consolidation", "dependency_optimization"],
                "quality_gates": [
                    "Services merged successfully",
                    "APIs compatible",
                    "Performance acceptable",
                    "Integration tests passing"
                ],
                "outputs": ["consolidated_services", "api_documentation", "performance_report"]
            },
            {
                "id": "infrastructure_optimization",
                "name": "Infrastructure Optimization",
                "agent": "cost-optimization-specialist",
                "duration": "1-3 weeks",
                "dependencies": ["service_consolidation"],
                "quality_gates": [
                    "Resources rightsized",
                    "Cost reduction achieved",
                    "Performance maintained",
                    "Monitoring updated"
                ],
                "outputs": ["infrastructure_plan", "cost_savings_report", "monitoring_config"]
            },
            {
                "id": "validation_deployment",
                "name": "Validation and Deployment",
                "agent": "integration-testing-specialist",
                "duration": "1-2 weeks",
                "dependencies": ["infrastructure_optimization"],
                "quality_gates": [
                    "All integration tests passing",
                    "Load testing successful",
                    "Security audit passed",
                    "Production deployment successful"
                ],
                "outputs": ["test_results", "load_test_report", "deployment_report"]
            }
        ],
        "duration_estimate": "8-20 weeks",
        "success_criteria": [
            "System count reduced by target percentage",
            "Infrastructure costs reduced",
            "Code duplication minimized",
            "Performance maintained or improved"
        ]
    },
    {
        "id": "platform-modernization",
        "name": "Platform Modernization Pipeline",
        "description": "Full technology stack modernization with incremental rollout",
        "category": "modernization",
        "priority": "P1",
        "stages": [
            {
                "id": "stack_assessment",
                "name": "Technology Stack Assessment",
                "agent": "modernization-specialist",
                "duration": "1-2 weeks",
                "dependencies": [],
                "quality_gates": [
                    "Current stack documented",
                    "Technical debt identified",
                    "Modernization opportunities assessed",
                    "Target stack selected"
                ],
                "outputs": ["stack_assessment", "debt_analysis", "target_stack_plan"]
            },
            {
                "id": "modernization_roadmap",
                "name": "Modernization Roadmap Development",
                "agent": "system-architecture-specialist",
                "duration": "1-2 weeks",
                "dependencies": ["stack_assessment"],
                "quality_gates": [
                    "Roadmap validated",
                    "Dependencies identified",
                    "Risk mitigation planned",
                    "Timeline established"
                ],
                "outputs": ["modernization_roadmap", "risk_mitigation_plan", "timeline"]
            },
            {
                "id": "framework_upgrade",
                "name": "Framework and Language Upgrade",
                "agent": "modernization-specialist",
                "duration": "4-12 weeks",
                "dependencies": ["modernization_roadmap"],
                "quality_gates": [
                    "Framework upgraded successfully",
                    "All tests passing",
                    "Performance validated",
                    "Breaking changes handled"
                ],
                "outputs": ["upgraded_framework", "test_results", "migration_guide"]
            },
            {
                "id": "api_modernization",
                "name": "API Modernization",
                "agent": "api-design-specialist",
                "duration": "3-8 weeks",
                "dependencies": ["framework_upgrade"],
                "parallel": True,
                "quality_gates": [
                    "APIs redesigned",
                    "Versioning implemented",
                    "Documentation complete",
                    "Backward compatibility ensured"
                ],
                "outputs": ["modernized_apis", "api_documentation", "compatibility_layer"]
            },
            {
                "id": "database_modernization",
                "name": "Database Modernization",
                "agent": "database-architecture-specialist",
                "duration": "2-6 weeks",
                "dependencies": ["framework_upgrade"],
                "parallel": True,
                "quality_gates": [
                    "Schema optimized",
                    "Query performance improved",
                    "Data migrated successfully",
                    "Integrity validated"
                ],
                "outputs": ["optimized_schema", "migration_scripts", "performance_report"]
            },
            {
                "id": "incremental_rollout",
                "name": "Incremental Rollout",
                "agent": "strangler-pattern-specialist",
                "duration": "4-12 weeks",
                "dependencies": ["api_modernization", "database_modernization"],
                "quality_gates": [
                    "Feature flags operational",
                    "Progressive rollout successful",
                    "Metrics monitored",
                    "Rollback capability verified"
                ],
                "outputs": ["rollout_report", "metrics_dashboard", "rollback_procedure"]
            }
        ],
        "duration_estimate": "15-42 weeks",
        "success_criteria": [
            "Platform fully modernized",
            "Performance improved",
            "Technical debt reduced",
            "Developer experience enhanced"
        ]
    }
]

def generate_agent(agent_def):
    """Generate agent markdown file from definition"""
    agent_id = agent_def["id"]
    capabilities_yaml = "\n    - ".join(agent_def["capabilities"])

    # Generate responsibilities (same as capabilities for consistency)
    responsibilities_yaml = "\n    - ".join(agent_def["capabilities"])

    content = f"""# {agent_def['name']} Agent

**{agent_def['description']}**

```agent-spec yaml
agent-spec:
  id: {agent_id}
  name: {agent_def['name']}
  version: 1.0.0
  description: {agent_def['description']}
  category: {agent_def['category']}
  priority: {agent_def['priority']}
  model: claude-sonnet-4-20250514

  capabilities:
    - {capabilities_yaml}

  responsibilities:
    - {responsibilities_yaml}

  tools:
    - Read
    - Write
    - Bash
    - Grep
    - Glob

  quality_requirements:
    - Zero compilation warnings
    - All quality gates passing
    - Comprehensive documentation
    - Best practices followed
    - Performance optimized

  integrations:
    - prismatic-mcp (platform intelligence)
    - github (version control)
    - context7 (documentation)

  workflow:
    - phase_1: Analysis and planning
    - phase_2: Design and architecture
    - phase_3: Implementation guidance
    - phase_4: Validation and testing
    - phase_5: Documentation and handoff
```

## Overview

The {agent_def['name']} agent provides {agent_def['description'].lower()}.

## Capabilities

{chr(10).join(f"### {i+1}. {cap}{chr(10)}Advanced {agent_def['category']} capability{chr(10)}" for i, cap in enumerate(agent_def['capabilities']))}

## Workflow

### Phase 1
```
Analysis and planning
```

### Phase 2
```
Design and architecture
```

### Phase 3
```
Implementation guidance
```

### Phase 4
```
Validation and testing
```

### Phase 5
```
Documentation and handoff
```

## Quality Gates

All operations MUST:
- Pass comprehensive validation
- Follow architectural best practices
- Include complete documentation
- Maintain performance standards
- Be production-ready

## Integration Examples

### Using Prismatic MCP
```elixir
# Execute operation via MCP
{{:ok, result}} = PrismaticClaude.Bridges.McpConnector.exec_tool(
  "prismatic_mcp",
  %{{tool: "{agent_def['category']}_operation", params: %{{}}}}
)
```

## Best Practices

1. **Analysis first** - Thorough analysis before implementation
2. **Documentation** - Comprehensive documentation of decisions
3. **Testing** - Validate all architectural decisions
4. **Performance** - Consider performance implications
5. **Scalability** - Design for future growth

## Usage via Commands

Primary commands for this agent are listed in the command registry.

See: `.aiad/commands/` for complete command specifications

## Related Agents

Related agents in the {agent_def['category']} category.

## Metadata

- **Created**: 2025-11-13
- **Wave**: 6 (Architecture & Integration Layer)
- **Status**: Production Ready
- **Last Updated**: 2025-11-13
"""

    file_path = AGENTS_DIR / f"{agent_id}.agent.md"
    with open(file_path, 'w') as f:
        f.write(content)

    return file_path

def generate_command(cmd_def):
    """Generate command markdown file from definition"""
    cmd_id = cmd_def["id"]

    # Generate parameters YAML - explicit loop to avoid list comprehension issues
    params_yaml_lines = []
    for param in cmd_def["parameters"]:
        params_yaml_lines.append(f"""    - name: {param['name']}
      type: {param['type']}
      required: {str(param['required']).lower()}
      description: {param['description']}""")
    params_yaml = "\n".join(params_yaml_lines)

    # Generate examples YAML
    examples_yaml_lines = []
    for example in cmd_def["examples"]:
        examples_yaml_lines.append(f"""    - usage: {example['usage']}
      description: {example['description']}""")
    examples_yaml = "\n".join(examples_yaml_lines)

    content = f"""# {cmd_def['name']} Command

**{cmd_def['description']}**

```command-spec yaml
command-spec:
  id: {cmd_id}
  name: {cmd_def['name']}
  version: 1.0.0
  description: {cmd_def['description']}
  category: {cmd_def['category']}
  priority: {cmd_def['priority']}

  agent: {cmd_def['agent']}

  parameters:
{params_yaml}

  usage: /{cmd_id} [parameters]

  examples:
{examples_yaml}

  quality_gates:
    - All validations pass
    - Best practices followed
    - Documentation complete
    - Performance acceptable

  related_commands:

```

## Overview

The /{cmd_id} command provides {cmd_def['description'].lower()}.

## Parameters

{chr(10).join(f'''### {param['name']}
- **Type**: {param['type']}
- **Required**: {param['required']}
- **Description**: {param['description']}
''' for param in cmd_def['parameters'])}

## Workflow

1. Analysis and validation
2. Strategy development
3. Implementation guidance
4. Quality verification
5. Documentation generation

## Examples

{chr(10).join(f'''### {example['description']}
```bash
{example['usage']}
```
{example['description']}
''' for example in cmd_def['examples'])}

## Quality Gates

- All validations pass
- Best practices followed
- Documentation complete
- Performance acceptable

## Best Practices

1. Thorough analysis before execution
2. Comprehensive documentation
3. Incremental implementation
4. Continuous validation
5. Performance monitoring

## Related Commands

Related commands in the {cmd_def['category']} category.

## Metadata

- **Created**: 2025-11-13
- **Wave**: 6 (Architecture & Integration Layer)
- **Status**: Production Ready
- **Last Updated**: 2025-11-13
"""

    file_path = COMMANDS_DIR / f"{cmd_id}.cmd.md"
    with open(file_path, 'w') as f:
        f.write(content)

    return file_path

def generate_pipeline(pipe_def):
    """Generate pipeline markdown file from definition"""
    pipe_id = pipe_def["id"]

    # Generate stages YAML
    stages_yaml_lines = []
    for stage in pipe_def["stages"]:
        deps = str(stage.get("dependencies", [])).replace("'", '"')
        parallel = str(stage.get("parallel", False)).lower()
        gates_yaml = "\n        - ".join(stage["quality_gates"])
        outputs_yaml = "\n        - ".join(stage["outputs"])

        stage_yaml = f"""    - id: {stage['id']}
      name: {stage['name']}
      agent: {stage['agent']}
      duration: {stage['duration']}
      dependencies: {deps}"""

        if stage.get("parallel"):
            stage_yaml += f"\n      parallel: {parallel}"

        stage_yaml += f"""
      quality_gates:
        - {gates_yaml}
      outputs:
        - {outputs_yaml}"""

        if stage.get("rollback_trigger"):
            stage_yaml += f"\n      rollback_trigger: {stage['rollback_trigger']}"

        stages_yaml_lines.append(stage_yaml)

    stages_yaml = "\n\n".join(stages_yaml_lines)

    # Generate success criteria
    success_yaml = "\n    - ".join(pipe_def["success_criteria"])

    content = f"""# {pipe_def['name']}

**{pipe_def['description']}**

```pipeline-spec yaml
pipeline-spec:
  id: {pipe_id}
  name: {pipe_def['name']}
  version: 1.0.0
  description: {pipe_def['description']}
  category: {pipe_def['category']}
  priority: {pipe_def['priority']}

  stages:
{stages_yaml}

  success_criteria:
    - {success_yaml}

  duration:
    estimated: {pipe_def['duration_estimate']}

  related:
    commands:
      - /architect
      - /integrate
      - /migrate
    agents:
      - system-architecture-specialist
      - integration-testing-specialist
    pipelines:
      - deployment
```

## Overview

The {pipe_def['name']} orchestrates {pipe_def['description'].lower()}.

## Pipeline Stages

{chr(10).join(f'''### {i+1}. {stage['name']} ({stage['duration']})

**Orchestrated by:** {stage['agent']}

**Validates:**
{chr(10).join(f"- {gate}" for gate in stage['quality_gates'])}

**Produces:**
{chr(10).join(f"- {output}" for output in stage['outputs'])}
''' for i, stage in enumerate(pipe_def['stages']))}

## Success Criteria

{chr(10).join(f"- {criterion}" for criterion in pipe_def['success_criteria'])}

## Duration

**Estimated Total**: {pipe_def['duration_estimate']}

## Best Practices

1. Thorough planning before execution
2. Incremental validation at each stage
3. Comprehensive documentation
4. Risk mitigation strategies
5. Rollback readiness

## Usage

```bash
# Execute via orchestrator
/rc1-orchestrate {pipe_id}
```

## Related Pipelines

Related pipelines in the {pipe_def['category']} category.

## Metadata

- **Created**: 2025-11-13
- **Wave**: 6 (Architecture & Integration Layer)
- **Status**: Production Ready
- **Last Updated**: 2025-11-13
"""

    file_path = PIPELINES_DIR / f"{pipe_id}.pipe.md"
    with open(file_path, 'w') as f:
        f.write(content)

    return file_path

def main():
    """Main execution"""
    print("Wave 6 AIAD Migration: Architecture & Integration Layer")
    print("=" * 70)

    # Generate agents
    print(f"\nGenerating {len(ARCHITECTURE_AGENTS)} agents...")
    agent_files = []
    for agent_def in ARCHITECTURE_AGENTS:
        file_path = generate_agent(agent_def)
        agent_files.append(file_path)
        print(f"  ✓ Created {agent_def['id']}")

    # Generate commands
    print(f"\nGenerating {len(ARCHITECTURE_COMMANDS)} commands...")
    command_files = []
    for cmd_def in ARCHITECTURE_COMMANDS:
        file_path = generate_command(cmd_def)
        command_files.append(file_path)
        print(f"  ✓ Created /{cmd_def['id']}")

    # Generate pipelines
    print(f"\nGenerating {len(ARCHITECTURE_PIPELINES)} pipelines...")
    pipeline_files = []
    for pipe_def in ARCHITECTURE_PIPELINES:
        file_path = generate_pipeline(pipe_def)
        pipeline_files.append(file_path)
        print(f"  ✓ Created {pipe_def['id']}")

    # Summary
    print("\n" + "=" * 70)
    print("Wave 6 Migration Complete!")
    print(f"  Agents:    {len(agent_files)}")
    print(f"  Commands:  {len(command_files)}")
    print(f"  Pipelines: {len(pipeline_files)}")
    print(f"  Total:     {len(agent_files) + len(command_files) + len(pipeline_files)}")
    print("=" * 70)

if __name__ == "__main__":
    main()
