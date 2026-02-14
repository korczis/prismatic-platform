+++
title = "performance-profiling-agent"
weight = 298
[extra]
domain = "domain"
level = "L3"
description = "The Performance Profiling Agent identifies performance issues:"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "otp", "seadf", "telemetry"]
domain_normalized = "general"
content_version = "1.0.0"
last_enhanced = "2026-02-01"
word_count = 136
quality_score = 31
+++

## Overview

The performance-profiling-agent operates as an L3 [Strategic Command](@/glossary/strategic-command.md) authority within the Prismatic Platform's performance domain, specializing in the identification and diagnosis of performance bottlenecks, resource contention, and efficiency degradation across the platform's [OTP](@/glossary/otp.md) runtime. Unlike the benchmarking agent that measures aggregate performance against baselines, this agent performs deep diagnostic profiling to pinpoint the specific functions, processes, and code paths responsible for performance issues. Its diagnostic outputs provide the actionable intelligence needed to resolve performance problems at their root cause.

Built on the [AIAD](@/glossary/aiad.md) standard, the profiling agent leverages [BEAM](@/glossary/beam.md) VM introspection tools including `:fprof`, `:eprof`, `:cprof`, and `:recon` to capture execution profiles at function, process, and scheduler levels. The [NO DOUBTS](@/glossary/no-doubts.md) principle requires that all performance diagnoses are backed by measured profile data rather than architectural speculation. The agent produces structured profiling reports that attribute performance impact to specific code locations with quantified time and memory contributions.

## Operational Domain

The performance profiling domain covers CPU profiling (function call counts and time distribution), memory profiling (allocation patterns and garbage collection impact), process profiling (message queue depths, reduction counts, and scheduler binding), and I/O profiling (file and network operation latency). The agent supports both on-demand profiling triggered by performance complaints and continuous light-weight monitoring that detects gradual degradation patterns through [telemetry](@/glossary/telemetry.md) analysis.

## Key Capabilities

- **Function-level CPU profiling** -- Captures execution time distribution across function calls, identifying hot functions that consume disproportionate CPU time relative to their operational value
- **Process-level diagnostics** -- Analyzes individual [OTP](@/glossary/otp.md) processes for message queue buildup, excessive reduction counts, memory growth patterns, and scheduler monopolization
- **Memory allocation analysis** -- Traces memory allocation patterns to identify functions that generate excessive garbage collection pressure through large binary creation or frequent small allocations
- **Distributed trace correlation** -- Connects profiling data with distributed trace spans from the service mesh to identify cross-process performance bottlenecks in multi-service workflows
- **[Autonomous operation](@/capabilities/autonomous-self-healing.md)** with triggered profiling sessions when telemetry signals indicate performance anomalies
- **[SEADF](@/glossary/seadf.md) integration** for evolutionary learning from profiling outcomes, improving future bottleneck prediction accuracy

## Authority Level

**L3** - Strategic Command - Multi-domain coordination with authority to initiate profiling sessions and publish diagnostic reports that drive performance remediation.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/profile cpu` | Initiate CPU profiling session for specified subsystem | L3+ |
| `/profile memory` | Run memory allocation analysis for specified processes | L3+ |
| `/profile diagnose` | Generate diagnostic report for a reported performance issue | L3+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [Performance Benchmarking Agent](@/agents/performance-benchmarking-agent.md) | Benchmark regressions trigger targeted profiling investigations |
| [service-mesh-specialist](@/agents/service-mesh-specialist.md) | Provides distributed trace data for cross-process profiling correlation |
| [marksman-jtac](@/agents/marksman-jtac.md) | Profiling results feed target designation for performance-focused engagements |
| [code-quality-commander](@/agents/code-quality-commander.md) | Performance diagnostics inform quality domain assessment |

## Enforcement

The [NO MERCY](@/glossary/no-mercy.md) doctrine requires that identified performance bottlenecks are resolved, not deferred. Profiling reports carry full diagnostic evidence per [NO DOUBTS](@/glossary/no-doubts.md), and all performance claims are backed by measured data with reproducibility instructions. Performance issues identified during profiling sessions are tracked until resolution.
