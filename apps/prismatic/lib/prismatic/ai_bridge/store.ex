defmodule Prismatic.AIBridge.Store do
  @moduledoc """
  Persistence port for the AI collaboration bus.

  Prismatic owns all mission state; this behaviour is the seam between the
  orchestrator and the backing store. `Prismatic.AIBridge.Store.Memory` provides
  an in-process implementation used by the vertical slice and tests. A durable
  `Store.Ecto` (backed by `Prismatic.Repo` + Oban) is the documented Phase-B
  expansion for restart survival — see the gap analysis.

  Events are append-only; collections (`:conversations`, `:handoffs`, `:claims`,
  `:decisions`, `:gates`, `:artifacts`) accumulate per mission.
  """

  alias Prismatic.AIBridge.{Event, Mission}

  @type ref :: term()
  @type collection :: :conversations | :handoffs | :claims | :decisions | :gates | :artifacts

  @callback put_mission(ref(), Mission.t()) :: :ok
  @callback fetch_mission(ref(), String.t()) :: {:ok, Mission.t()} | :error
  @callback list_missions(ref()) :: [Mission.t()]
  @callback append_event(ref(), Event.t()) :: :ok
  @callback list_events(ref(), String.t()) :: [Event.t()]
  @callback put(ref(), String.t(), collection(), term()) :: :ok
  @callback list(ref(), String.t(), collection()) :: [term()]
end
