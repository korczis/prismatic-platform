+++
title = "Protocol"
weight = 43
[extra]
description = "Elixir mechanism for type-based polymorphic dispatch"
category = "elixir"
related_terms = ["behaviour", "adapter-pattern", "otp", "sparkline", "elixir", "umbrella-application"]
+++

## Definition

A Protocol in Elixir is a mechanism for achieving polymorphism based on data types. Protocols define a set of functions that can be implemented for any data type, enabling different structs and types to respond to the same function calls with type-specific behavior. Unlike behaviours (module-level contracts), protocols dispatch based on the first argument's type at runtime, enabling open extension without modifying existing code.

## Context in Prismatic

Within the Prismatic Platform, protocols are used in the storage core (`prismatic_storage_core`) to define traits that various data types can implement. This enables uniform operations across different entity types (assets, agents, findings) regardless of their underlying structure. The platform's functional purity mandate means protocols handle type dispatch at system edges while keeping internal logic pure. Protocols complement behaviours: behaviours define module contracts, protocols define type contracts.

## Key Characteristics

- **Type-Based Dispatch**: Functions dispatch on the first argument's data type for runtime polymorphism
- **Open Extension**: New implementations can be added for existing protocols without modifying source code
- **Compile-Time Safety**: Missing protocol implementations produce clear compile-time warnings
- **Complementary to Behaviours**: Protocols handle type contracts while behaviours handle module contracts

## Related Terms

- [Behaviour](@/glossary/behaviour.md) - Module-level callback specifications complementing protocols
- [Adapter Pattern](@/glossary/adapter-pattern.md) - Storage abstraction using both protocols and behaviours
- [OTP](@/glossary/otp.md) - Framework context providing protocol infrastructure
- [Elixir](@/glossary/elixir.md) - The language providing the protocol mechanism
- [Umbrella Application](@/glossary/umbrella-application.md) - Cross-app protocol definitions for shared contracts

## See Also

- [Technologies](@/technologies/_index.md) - Technology stack details
- [Architecture](@/architecture/_index.md) - Platform architecture overview
