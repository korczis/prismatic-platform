---
schema: context/v1
id: ai.repo.mesh
kind: context
title: Mesh declaration
description: The mesh declaration of this repository: which discovery transports run, which node keys are trusted, and whether checkouts cooperate.
status: active
scope: subtree
providers: ["*"]
audience: [human, agent]
composition: extend
order: 100
---

# Mesh declaration

`prismatic.yaml` is read by this checkout's shared server at start; a change takes effect after `majordomus serve stop` and `majordomus serve ensure`. `trust.allow` holds public keys only, never a secret. Check the result with `majordomus mesh status` and `majordomus mesh doctor`.
