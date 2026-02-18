defmodule PrismaticHydraNexus do
  @moduledoc """
  Coordination layer between PrismaticHydra (intelligence pipeline) and
  PrismaticNexus (entity resolution).

  PrismaticHydraNexus bridges the gap between continuous intelligence gathering
  and unified entity resolution. It coordinates:

  - Adapter output to entity transformation
  - Entity lifecycle management across pipeline stages
  - Cross-adapter entity correlation and deduplication
  - Pipeline-to-store synchronization

  ## Architecture

  ### Coordination Layer

  - `PrismaticHydraNexus.Coordination.Conductor` - Orchestrates Hydra-to-Nexus data flow
  - `PrismaticHydraNexus.Coordination.EntityEmitter` - Transforms adapter output to entities

  ## Usage

      # Get coordination status
      PrismaticHydraNexus.status()

      # Emit an entity from adapter output
      PrismaticHydraNexus.Coordination.EntityEmitter.emit(adapter_output)

      # Get conductor metrics
      PrismaticHydraNexus.Coordination.Conductor.metrics()
  """

  @doc """
  Returns the version of the HydraNexus coordination layer.
  """
  @spec version() :: String.t()
  def version do
    case Application.spec(:prismatic_hydra_nexus, :vsn) do
      nil -> "0.1.0"
      vsn -> to_string(vsn)
    end
  end

  @doc """
  Returns the overall coordination status.
  """
  @spec status() :: map()
  def status do
    %{
      version: version(),
      hydra_status: safe_call(fn -> PrismaticHydra.status() end),
      nexus_status: safe_call(fn -> PrismaticNexus.status() end),
      conductor_metrics: safe_call(fn -> PrismaticHydraNexus.Coordination.Conductor.metrics() end),
      dispatcher_metrics: safe_call(fn -> PrismaticHydraNexus.Resolution.Dispatcher.metrics() end),
      coordination_state: :active
    }
  end

  @doc """
  Dispatches a Hydra change event for entity resolution.
  """
  @spec dispatch_for_resolution(map()) :: :ok | {:error, term()}
  def dispatch_for_resolution(event) when is_map(event) do
    PrismaticHydraNexus.Resolution.Dispatcher.dispatch(event)
  end

  @doc """
  Dispatches a batch of events for resolution.
  """
  @spec dispatch_batch_for_resolution([map()]) :: {:ok, non_neg_integer()}
  def dispatch_batch_for_resolution(events) when is_list(events) do
    PrismaticHydraNexus.Resolution.Dispatcher.dispatch_batch(events)
  end

  @spec safe_call(function()) :: term()
  defp safe_call(fun) do
    fun.()
  rescue
    _ -> :unavailable
  end
end
