# Evo Stats

Test folder mirroring the lib hierarchy. Documents the test categories grouped here.

_Path: `apps/prismatic/test/prismatic/evo_stats`_

## Navigation

- **Parent**: [prismatic/](../README.md)
- **Children**: (leaf directory) # RDME:NO_CHILDREN

## Test Categories

- `convergence_test.exs`: deterministic regression tests for effective sample size
  and Gelman-Rubin. Chains are generated after seeding the process.
- `bayesian_genetics_test.exs`: closed-form KL divergence, `:infinity` and typed
  errors.
- `coordinator_test.exs`: the Coordinator honours each run's breeding settings.
- The Pareto hypervolume tests live in `../evo_stats_test.exs`, beside `EvoStats`.
- `property_test.exs`: StreamData properties for cache keys, distribution invariants,
  genetic operators, KL divergence, convergence detection and hypervolume (`:property`).
- `integration_test.exs`: the EvoStats runtime end to end.

---

> Auto-scaffolded by `mix readme.scaffold`. Replace this paragraph with a
> short description of what lives in this directory: which problem it solves,
> how it fits into the parent module, and any invariants worth knowing.

[Up to prismatic](../../../README.md)
