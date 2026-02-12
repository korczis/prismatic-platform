+++
title = "Behaviour"
weight = 42
[extra]
category = "elixir"
description = "Elixir callback specification for polymorphic module contracts"
related_terms = ["protocol", "genserver", "otp", "adapter-pattern", "sparkline", "dialyzer", "typespec", "supervisor"]
+++

## Definition

A Behaviour in Elixir is a module-level callback specification that defines a set of functions a conforming module must implement. Behaviours provide compile-time guarantees through `@callback` attributes, enabling polymorphism at the module level. OTP behaviours like GenServer, Supervisor, and Application are the most common examples, but custom behaviours are used extensively for domain-specific contracts. Unlike protocols (which dispatch on data types), behaviours dispatch on modules, making them ideal for defining pluggable subsystem interfaces.

## Context in Prismatic

Within the Prismatic Platform, behaviours enforce contract compliance across the storage adapter system, agent definitions, and pipeline components. The storage core (`prismatic_storage_core`) defines behaviours that all 7 storage adapters must implement. The `@impl` annotation is mandatory with 709+ implementations tracked and zero violations enforced by Dialyzer. Custom behaviours ensure that AIAD agent modules conform to required interfaces while allowing domain-specific implementation freedom. The SPARKLINE NEXT initiative relies on behaviours for compile-time contract enforcement across inter-application APIs.

## Key Characteristics

- **Compile-Time Verification**: Dialyzer validates that all `@callback` functions are implemented with correct signatures
- **@impl Tracking**: 709+ `@impl` annotations are tracked platform-wide with zero violations permitted
- **Storage Contracts**: `prismatic_storage_core` defines the behaviour that all 7 storage adapters must conform to
- **OTP Foundation**: GenServer, Supervisor, and Application behaviours form the backbone of the platform's process architecture

## Related Terms

- [Protocol](@/glossary/protocol.md) - Type-based dispatch complementing module-based behaviours
- [GenServer](@/glossary/genserver.md) - Core OTP behaviour for stateful server processes
- [Adapter Pattern](@/glossary/adapter-pattern.md) - Storage pattern using behaviours for backend contracts
- [Dialyzer](@/glossary/dialyzer.md) - Static analysis tool verifying behaviour compliance
- [Typespec](@/glossary/typespec.md) - Type annotations used in `@callback` definitions
- [Sparkline](@/glossary/sparkline.md) - Contract-locked system relying on behaviour-based interfaces

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
