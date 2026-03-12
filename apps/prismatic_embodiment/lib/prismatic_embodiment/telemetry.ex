defmodule PrismaticEmbodiment.Telemetry do
  @moduledoc """
  Telemetry handler for PrismaticEmbodiment.

  Provides observability for community analysis operations,
  including metrics, logging, and audit trails.
  """

  use GenServer

  require Logger

  @events [
    [:prismatic_embodiment, :enter_community],
    [:prismatic_embodiment, :build_presence],
    [:prismatic_embodiment, :accumulate_reputation],
    [:prismatic_embodiment, :adapt_language],
    [:prismatic_embodiment, :analyze_trust],
    [:prismatic_embodiment, :extract_ontology]
  ]

  @doc """
  Starts the telemetry handler.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    :telemetry.attach_many(
      "prismatic-embodiment-telemetry",
      @events,
      &__MODULE__.handle_event/4,
      nil
    )

    {:ok, %{event_count: 0}}
  end

  @impl true
  def terminate(_reason, _state) do
    :telemetry.detach("prismatic-embodiment-telemetry")
    :ok
  end

  @doc """
  Handles telemetry events.
  """
  @spec handle_event(list(atom()), map(), map(), term()) :: :ok
  def handle_event(event, measurements, metadata, _config) do
    event_name = Enum.join(event, ".")

    Logger.debug(
      "[PrismaticEmbodiment] #{event_name} - #{inspect(measurements)} - #{inspect(metadata)}"
    )

    :ok
  end
end
