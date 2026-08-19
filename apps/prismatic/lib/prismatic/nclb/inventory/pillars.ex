# TACH:EXEMPT - Infrastructure module, not business logic
defmodule Prismatic.NCLB.Inventory.Pillars do
  @moduledoc """
  Canonical doctrine pillar list, as a plain library module.

  This list previously lived in `Mix.Tasks.Check.Doctrines`, which forced a
  library-to-Mix.Task dependency: `PlatformTruth` — and therefore
  `PlatformTruthCache`, a GenServer in the Phoenix supervision tree — depended
  on a Mix task module at runtime. Mix tasks are not guaranteed to be loaded in
  a release, so the dependency pointed the wrong way. The list now lives here
  and `Mix.Tasks.Check.Doctrines.all_pillars/0` delegates to it.

  ## Wired versus documented

  A pillar is "wired" when the doctrine runner can execute it. Several pillars
  are documented in CLAUDE.md without a checker module (3NL, CZE, BURL, CDUP,
  SCTX, FAST) and are deliberately absent here; conversely `mloc` has a checker
  module that no runner references. Documented-but-unwired pillars are listed
  separately so the inventory can report the gap instead of hiding it behind a
  hardcoded offset.
  """

  @wired ~w(zero perf seal deps docs otel rdme tach nmnd nmsc nwb fllm m5m nclb nllb gitl know hygiene orch team)a

  # Documented in platform doctrine but carrying no checker module in the
  # doctrine runner. Listed explicitly so the count difference is evidence
  # rather than an unexplained "+1" in the enforcement report.
  @documented_unwired ~w(3nl cze burl cdup sctx fast)a

  @doc """
  The pillars the doctrine runner can execute.

  ## Examples

      iex> pillars = Prismatic.NCLB.Inventory.Pillars.wired()
      iex> :zero in pillars
      true
      iex> :fast in pillars
      false

  """
  @spec wired() :: [atom()]
  def wired, do: @wired

  @doc """
  Pillars declared in platform doctrine that have no checker module.

  ## Examples

      iex> :sctx in Prismatic.NCLB.Inventory.Pillars.documented_unwired()
      true

  """
  @spec documented_unwired() :: [atom()]
  def documented_unwired, do: @documented_unwired

  @doc """
  Every pillar name the platform declares, wired or not, sorted.

  ## Examples

      iex> all = Prismatic.NCLB.Inventory.Pillars.declared()
      iex> length(all) == length(Prismatic.NCLB.Inventory.Pillars.wired()) +
      ...>   length(Prismatic.NCLB.Inventory.Pillars.documented_unwired())
      true

  """
  @spec declared() :: [atom()]
  def declared, do: Enum.sort(@wired ++ @documented_unwired)
end
