defmodule Prismatic.Investigations.ProgressTracker do
  @moduledoc """
  Real-time progress tracking for investigations via Phoenix PubSub.

  Provides a unified interface for broadcasting progress updates during
  investigation execution. LiveView components can subscribe to receive
  real-time updates as investigations progress through their phases.

  ## Features

  - Real-time progress updates via Phoenix PubSub
  - Structured progress events with stage, percentage, and message
  - Support for both investigation runs and general progress tracking
  - Integration with existing MCP Context Manager broadcasts
  - Optional progress persistence to database

  ## PubSub Topics

  Progress updates are broadcast to these topics:

  - `investigation:progress:<investigation_id>` - Investigation-specific updates
  - `investigation:progress:all` - Global progress feed (all investigations)

  ## Progress Structure

  Progress events follow this structure:

      %{
        investigation_id: "uuid",
        stage: :initializing | :gathering | :analyzing | :reporting | :completed,
        percentage: 0..100,
        message: "Processing agent X...",
        timestamp: ~U[2025-12-16 10:00:00Z],
        metadata: %{}
      }

  ## Usage

  ### Broadcasting Progress

      # Broadcast progress update
      ProgressTracker.broadcast_progress(investigation_id, %{
        stage: :gathering,
        percentage: 35,
        message: "Collecting OSINT data from 3 agents..."
      })

  ### Subscribing to Progress

      # In LiveView mount/3
      def mount(%{"id" => id}, _session, socket) do
        if connected?(socket) do
          ProgressTracker.subscribe(id)
        end
        {:ok, socket}
      end

      # Handle progress updates
      def handle_info({:progress_update, progress}, socket) do
        {:noreply, assign(socket, :progress, progress)}
      end

  ## Integration with Pipeline

  The PhaseExecutor and RunCoordinator automatically call ProgressTracker
  at key pipeline stages to broadcast updates to connected LiveView clients.

  ## Examples

      # Subscribe to investigation progress
      :ok = ProgressTracker.subscribe("550e8400-e29b-41d4-a716-446655440000")

      # Broadcast progress update
      :ok = ProgressTracker.broadcast_progress("550e8400-e29b-41d4-a716-446655440000", %{
        stage: :gathering,
        percentage: 45,
        message: "Agent email-intelligence-specialist completed"
      })

      # Unsubscribe when done
      :ok = ProgressTracker.unsubscribe("550e8400-e29b-41d4-a716-446655440000")
  """

  require Logger

  alias Phoenix.PubSub

  # Topic prefixes
  @topic_prefix "investigation:progress:"
  @global_topic "investigation:progress:all"

  # Valid progress stages
  @valid_stages [
    :initializing,
    :gathering,
    :analyzing,
    :reporting,
    :completed,
    :failed,
    :cancelled
  ]

  @type investigation_id :: String.t() | Ecto.UUID.t()
  @type stage ::
          :initializing
          | :gathering
          | :analyzing
          | :reporting
          | :completed
          | :failed
          | :cancelled
  @type progress :: %{
          required(:investigation_id) => investigation_id(),
          required(:stage) => stage(),
          required(:percentage) => non_neg_integer(),
          required(:message) => String.t(),
          required(:timestamp) => DateTime.t(),
          optional(:metadata) => map()
        }
  @type progress_input :: %{
          optional(:stage) => stage(),
          optional(:percentage) => non_neg_integer(),
          optional(:message) => String.t(),
          optional(:metadata) => map()
        }

  # =============================================================================
  # PUBLIC API - Subscription Management
  # =============================================================================

  @doc """
  Subscribe to progress updates for a specific investigation.

  After subscribing, the calling process will receive messages in the format:
  `{:progress_update, progress}` where `progress` is a map containing
  investigation_id, stage, percentage, message, and timestamp.

  ## Parameters

    - `investigation_id` - UUID or string ID of the investigation

  ## Returns

    - `:ok` - Successfully subscribed

  ## Examples

      iex> ProgressTracker.subscribe("550e8400-e29b-41d4-a716-446655440000")
      :ok

      # In handle_info:
      def handle_info({:progress_update, progress}, socket) do
        # progress = %{investigation_id: "...", stage: :gathering, percentage: 35, ...}
        {:noreply, assign(socket, :progress, progress)}
      end
  """
  @spec subscribe(investigation_id()) :: :ok
  def subscribe(investigation_id) do
    topic = topic(investigation_id)
    PubSub.subscribe(get_pubsub_name(), topic)
    Logger.debug("Subscribed to progress updates for investigation: #{investigation_id}")
    :ok
  end

  @doc """
  Subscribe to the global progress feed for all investigations.

  Useful for dashboards that need to monitor multiple investigations.

  ## Returns

    - `:ok` - Successfully subscribed

  ## Examples

      iex> ProgressTracker.subscribe_all()
      :ok
  """
  @spec subscribe_all() :: :ok
  def subscribe_all do
    PubSub.subscribe(get_pubsub_name(), @global_topic)
    Logger.debug("Subscribed to global progress feed")
    :ok
  end

  @doc """
  Unsubscribe from progress updates for a specific investigation.

  ## Parameters

    - `investigation_id` - UUID or string ID of the investigation

  ## Returns

    - `:ok` - Successfully unsubscribed

  ## Examples

      iex> ProgressTracker.unsubscribe("550e8400-e29b-41d4-a716-446655440000")
      :ok
  """
  @spec unsubscribe(investigation_id()) :: :ok
  def unsubscribe(investigation_id) do
    topic = topic(investigation_id)
    PubSub.unsubscribe(get_pubsub_name(), topic)
    Logger.debug("Unsubscribed from progress updates for investigation: #{investigation_id}")
    :ok
  end

  @doc """
  Unsubscribe from the global progress feed.

  ## Returns

    - `:ok` - Successfully unsubscribed

  ## Examples

      iex> ProgressTracker.unsubscribe_all()
      :ok
  """
  @spec unsubscribe_all() :: :ok
  def unsubscribe_all do
    PubSub.unsubscribe(get_pubsub_name(), @global_topic)
    Logger.debug("Unsubscribed from global progress feed")
    :ok
  end

  # =============================================================================
  # PUBLIC API - Progress Broadcasting
  # =============================================================================

  @doc """
  Broadcast a progress update for an investigation.

  Sends progress update to all subscribers of the investigation-specific topic
  and the global progress feed.

  ## Parameters

    - `investigation_id` - UUID or string ID of the investigation
    - `progress_data` - Map with progress information:
      - `:stage` - Current stage (optional, defaults to :initializing)
      - `:percentage` - Completion percentage 0-100 (optional, defaults to 0)
      - `:message` - Human-readable progress message (optional)
      - `:metadata` - Additional metadata (optional)

  ## Returns

    - `:ok` - Broadcast successful
    - `{:error, reason}` - Broadcast failed

  ## Examples

      # Basic progress update
      iex> ProgressTracker.broadcast_progress(investigation_id, %{
      ...>   stage: :gathering,
      ...>   percentage: 35,
      ...>   message: "Collecting OSINT data..."
      ...> })
      :ok

      # Progress with metadata
      iex> ProgressTracker.broadcast_progress(investigation_id, %{
      ...>   stage: :analyzing,
      ...>   percentage: 65,
      ...>   message: "Running IR analysis",
      ...>   metadata: %{agents_active: ["risk-intelligence-commander"]}
      ...> })
      :ok
  """
  @spec broadcast_progress(investigation_id(), progress_input()) :: :ok | {:error, term()}
  def broadcast_progress(investigation_id, progress_data) do
    progress = build_progress(investigation_id, progress_data)

    Logger.info(
      "Broadcasting progress: investigation=#{investigation_id} stage=#{progress.stage} " <>
        "percentage=#{progress.percentage} message=\"#{progress.message}\""
    )

    # Broadcast to investigation-specific topic
    topic = topic(investigation_id)

    case PubSub.broadcast(get_pubsub_name(), topic, {:progress_update, progress}) do
      :ok ->
        # Also broadcast to global topic
        PubSub.broadcast(get_pubsub_name(), @global_topic, {:progress_update, progress})
        :ok

      {:error, reason} = error ->
        Logger.error("Failed to broadcast progress: #{inspect(reason)}")
        error
    end
  rescue
    error ->
      Logger.error("Progress broadcast failed: #{inspect(error)}")
      {:error, {:broadcast_failed, error}}
  end

  @doc """
  Broadcast a stage transition event.

  Convenience function for broadcasting when an investigation transitions
  between major stages.

  ## Parameters

    - `investigation_id` - UUID or string ID of the investigation
    - `stage` - The new stage
    - `message` - Optional message describing the transition

  ## Returns

    - `:ok` - Broadcast successful

  ## Examples

      iex> ProgressTracker.broadcast_stage_transition(investigation_id, :analyzing,
      ...>   "Starting IR analysis phase")
      :ok
  """
  @spec broadcast_stage_transition(investigation_id(), stage(), String.t()) :: :ok
  def broadcast_stage_transition(investigation_id, stage, message \\ nil) do
    percentage = stage_percentage(stage)
    message = message || default_stage_message(stage)

    broadcast_progress(investigation_id, %{
      stage: stage,
      percentage: percentage,
      message: message
    })
  end

  @doc """
  Broadcast completion of an investigation.

  ## Parameters

    - `investigation_id` - UUID or string ID of the investigation
    - `success` - Whether the investigation completed successfully (default: true)
    - `message` - Optional completion message

  ## Returns

    - `:ok` - Broadcast successful

  ## Examples

      # Successful completion
      iex> ProgressTracker.broadcast_completion(investigation_id, true,
      ...>   "Investigation completed successfully")
      :ok

      # Failed completion
      iex> ProgressTracker.broadcast_completion(investigation_id, false,
      ...>   "Investigation failed: timeout")
      :ok
  """
  @spec broadcast_completion(investigation_id(), boolean(), String.t() | nil) :: :ok
  def broadcast_completion(investigation_id, success \\ true, message \\ nil) do
    stage = if success, do: :completed, else: :failed
    percentage = if success, do: 100, else: stage_percentage(:failed)
    message = message || if success, do: "Investigation completed", else: "Investigation failed"

    broadcast_progress(investigation_id, %{
      stage: stage,
      percentage: percentage,
      message: message
    })
  end

  # =============================================================================
  # PUBLIC API - Stage Helpers
  # =============================================================================

  @doc """
  Get all valid progress stages.

  ## Returns

    - List of valid stage atoms

  ## Examples

      iex> ProgressTracker.valid_stages()
      [:initializing, :gathering, :analyzing, :reporting, :completed, :failed, :cancelled]
  """
  @spec valid_stages() :: [stage()]
  def valid_stages, do: @valid_stages

  @doc """
  Get the default percentage for a stage.

  ## Parameters

    - `stage` - The progress stage

  ## Returns

    - Integer percentage (0-100)

  ## Examples

      iex> ProgressTracker.stage_percentage(:gathering)
      35
  """
  @spec stage_percentage(stage()) :: non_neg_integer()
  def stage_percentage(:initializing), do: 0
  def stage_percentage(:gathering), do: 35
  def stage_percentage(:analyzing), do: 65
  def stage_percentage(:reporting), do: 85
  def stage_percentage(:completed), do: 100
  def stage_percentage(:failed), do: 0
  def stage_percentage(:cancelled), do: 0
  def stage_percentage(_), do: 0

  @doc """
  Get the PubSub topic for an investigation.

  ## Parameters

    - `investigation_id` - UUID or string ID of the investigation

  ## Returns

    - Topic string

  ## Examples

      iex> ProgressTracker.topic("550e8400-e29b-41d4-a716-446655440000")
      "investigation:progress:550e8400-e29b-41d4-a716-446655440000"
  """
  @spec topic(investigation_id()) :: String.t()
  def topic(investigation_id), do: @topic_prefix <> to_string(investigation_id)

  # =============================================================================
  # PRIVATE HELPERS
  # =============================================================================

  @spec build_progress(investigation_id(), progress_input()) :: progress()
  defp build_progress(investigation_id, progress_data) do
    stage = Map.get(progress_data, :stage, :initializing)
    percentage = Map.get(progress_data, :percentage, stage_percentage(stage))
    message = Map.get(progress_data, :message, default_stage_message(stage))
    metadata = Map.get(progress_data, :metadata, %{})

    %{
      investigation_id: to_string(investigation_id),
      stage: validate_stage(stage),
      percentage: clamp_percentage(percentage),
      message: to_string(message),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: metadata
    }
  end

  @spec validate_stage(stage() | atom()) :: stage()
  defp validate_stage(stage) when stage in @valid_stages, do: stage

  defp validate_stage(stage) do
    Logger.warning("Invalid progress stage: #{inspect(stage)}, defaulting to :initializing")
    :initializing
  end

  @spec clamp_percentage(integer()) :: non_neg_integer()
  defp clamp_percentage(percentage) when percentage < 0, do: 0
  defp clamp_percentage(percentage) when percentage > 100, do: 100
  defp clamp_percentage(percentage), do: percentage

  @spec default_stage_message(stage()) :: String.t()
  defp default_stage_message(:initializing), do: "Initializing investigation..."
  defp default_stage_message(:gathering), do: "Gathering intelligence data..."
  defp default_stage_message(:analyzing), do: "Analyzing collected data..."
  defp default_stage_message(:reporting), do: "Generating report..."
  defp default_stage_message(:completed), do: "Investigation completed"
  defp default_stage_message(:failed), do: "Investigation failed"
  defp default_stage_message(:cancelled), do: "Investigation cancelled"
  defp default_stage_message(_), do: "Processing..."

  @spec get_pubsub_name() :: atom()
  defp get_pubsub_name do
    # Use Prismatic.PubSub as the primary PubSub for core application
    # This is started by the Prismatic application supervisor
    Prismatic.PubSub
  end
end
