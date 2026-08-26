defmodule Prismatic.Dev do
  @moduledoc """
  Prismatic Dev Substrate — the repository-owned developer tooling domain.

  This app is the canonical home of developer/CI orchestration capabilities
  for the consolidation program documented in
  `docs/development/tooling-consolidation/`:

    * `Prismatic.Dev.Validation` — the canonical validation graph (EPIC 1)
    * `Prismatic.Dev.Env` — worktree environment resolution (EPIC 2)
    * `Prismatic.Dev.Fingerprint` — versioned build fingerprint (EPIC 2)

  Later epics add Cache/Artifact and Runner capabilities under this
  namespace. The app is deliberately pure-stdlib so it stays
  buildable and runnable even when the wider umbrella does not compile.
  """

  @doc """
  The app's semantic version of the substrate contract.

  ## Examples

      iex> Prismatic.Dev.substrate_version()
      "1"
  """
  @spec substrate_version() :: String.t()
  def substrate_version, do: "1"
end
