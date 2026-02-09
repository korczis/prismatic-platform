+++
title = "Protocol"
weight = 43
[extra]
description = "Elixir mechanism for type-based polymorphic dispatch"
category = "elixir"
related_terms = ["behaviour", "adapter-pattern", "otp", "sparkline"]
+++

## Definition

A Protocol in Elixir is a mechanism for achieving polymorphism based on data types. Protocols define a set of functions that can be implemented for any data type, enabling different structs and types to respond to the same function calls with type-specific behavior. Unlike behaviours (module-level), protocols dispatch based on the first argument's type at runtime.

## Context

Within the Prismatic Platform, protocols are used in the storage core (`prismatic_storage_core`) to define traits that various data types can implement. This enables uniform operations across different entity types (assets, agents, findings) regardless of their underlying structure. The platform's functional purity mandate means protocols handle type dispatch at system edges while keeping internal logic pure. Protocols complement behaviours: behaviours define module contracts, protocols define type contracts.

## See Also

- [Behaviour](/glossary/behaviour/) - Module-level callback specifications
- [Adapter Pattern](/glossary/adapter-pattern/) - Uses both protocols and behaviours
- [OTP](/glossary/otp/) - Framework context for protocols
- [Umbrella Application](/glossary/umbrella-application/) - Cross-app protocol definitions
