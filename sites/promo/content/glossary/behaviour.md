+++
title = "Behaviour"
weight = 42
[extra]
description = "Elixir callback specification for polymorphic module contracts"
category = "elixir"
related_terms = ["protocol", "genserver", "otp", "adapter-pattern", "sparkline", "dialyzer"]
+++

## Definition

A Behaviour in Elixir is a module-level callback specification that defines a set of functions a conforming module must implement. Behaviours provide compile-time guarantees through `@callback` attributes, enabling polymorphism at the module level. OTP behaviours like GenServer, Supervisor, and Application are the most common examples, but custom behaviours are used extensively for domain-specific contracts.

## Context

Within the Prismatic Platform, behaviours enforce contract compliance across the storage adapter system, agent definitions, and pipeline components. The storage core (`prismatic_storage_core`) defines behaviours that all 7 storage adapters must implement. The `@impl` annotation is mandatory with 709+ implementations tracked and zero violations. Custom behaviours ensure that AIAD agent modules conform to required interfaces while allowing domain-specific implementation freedom.

## See Also

- [Protocol](/glossary/protocol/) - Type-based dispatch (complementary to behaviours)
- [GenServer](/glossary/genserver/) - Core OTP behaviour
- [Adapter Pattern](/glossary/adapter-pattern/) - Pattern using behaviours for contracts
- [OTP](/glossary/otp/) - Framework providing standard behaviours
