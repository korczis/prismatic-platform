# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Namespace module
defmodule Prismatic.PrismaticUI do
  @moduledoc """
  UI-agnostic data contracts for the Prismatic visual component system.

  This module is the backend-safe boundary between Prismatic domain data
  and the `PrismaticWeb.Components.PrismaticUI.*` LiveView components.

  ## Contracts

    * `Prismatic.PrismaticUI.MetricSnapshot` — single numeric metric with
      label, value, unit, trend, tone.
    * `Prismatic.PrismaticUI.WidgetState` — envelope describing a panel's
      runtime state (loading? empty? error?).
    * `Prismatic.PrismaticUI.VisualContract` — declarative spec for a
      visualization frame (kind + data + options + hook payload).

  ## Design principles

    * Pure structs, no Phoenix or LiveView imports.
    * Tones / statuses / kinds are atoms validated at struct boundary.
    * All numeric values are stored as numbers, never pre-formatted strings.
    * Display formatting is a UI concern — handled in the component layer.
  """

  alias Prismatic.PrismaticUI.{MetricSnapshot, VisualContract, WidgetState}

  @typedoc "Tone semantics used across primitives (chips, meters, badges)."
  @type tone :: :neutral | :good | :warn | :bad | :info | :violet

  @typedoc "Status semantics used by status pills."
  @type status :: :online | :running | :idle | :warning | :critical | :unknown | :verified

  @typedoc "Visualization kinds (maps 1:1 to phx-hook target)."
  @type visual_kind :: :chart | :graph | :three | :p5 | :cytoscape

  @doc "Returns the canonical list of valid tones."
  @spec tones() :: [tone()]
  def tones, do: [:neutral, :good, :warn, :bad, :info, :violet]

  @doc "Returns the canonical list of valid statuses."
  @spec statuses() :: [status()]
  def statuses, do: [:online, :running, :idle, :warning, :critical, :unknown, :verified]

  @doc "Returns the canonical list of valid visualization kinds."
  @spec visual_kinds() :: [visual_kind()]
  def visual_kinds, do: [:chart, :graph, :three, :p5, :cytoscape]

  @doc "Convenience constructor — see `MetricSnapshot.new/1`."
  @spec metric(map() | keyword()) :: MetricSnapshot.t()
  def metric(attrs), do: MetricSnapshot.new(attrs)

  @doc "Convenience constructor — see `WidgetState.new/1`."
  @spec widget(map() | keyword()) :: WidgetState.t()
  def widget(attrs), do: WidgetState.new(attrs)

  @doc "Convenience constructor — see `VisualContract.new/1`."
  @spec visual(map() | keyword()) :: VisualContract.t()
  def visual(attrs), do: VisualContract.new(attrs)
end
