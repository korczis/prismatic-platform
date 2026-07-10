# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Behaviour definition
defmodule Prismatic.PrismaticUI.Behaviours.WidgetSource do
  @moduledoc """
  Behaviour every Prismatic widget adapter must implement.

  A widget source is the canonical bridge between an upstream Prismatic
  capability (telemetry, agents, MCP, graph, simulation, ...) and the
  runtime UI. It owns identity, capability declaration, default params,
  snapshot fetching, and interaction routing.

  Adapters that cannot reach their real source MUST still respond with a
  valid `WidgetContract` whose `provenance.demo?` is `true` — the
  registry never accepts `{:ok, nil}` or silent failure.
  """

  alias Prismatic.PrismaticUI.{InteractionEvent, WidgetContract}

  @callback id() :: atom() | String.t()
  @callback label() :: String.t()
  @callback family() :: WidgetContract.family()
  @callback capabilities() :: [WidgetContract.capability()]
  @callback default_params() :: map()
  @callback snapshot(params :: map()) ::
              {:ok, WidgetContract.t()} | {:error, term()}
  @callback handle_interaction(InteractionEvent.t(), state :: map()) ::
              {:ok, map()} | {:error, term()}

  @optional_callbacks [handle_interaction: 2]
end
