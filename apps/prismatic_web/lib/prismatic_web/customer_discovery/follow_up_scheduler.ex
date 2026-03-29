defmodule PrismaticWeb.CustomerDiscovery.FollowUpScheduler do
  @moduledoc """
  GenServer for automated follow-up scheduling and execution.

  Processes scheduled follow-ups in the background, executing email and LinkedIn
  outreach at the appropriate times while respecting rate limits.

  PLAT-3032: Automated follow-up scheduling system.

  ## Features

  - Background processing of scheduled follow-ups
  - Automatic retry with exponential backoff on failures
  - Rate limit respect for email and LinkedIn services
  - Cancellation logic when prospects respond or convert
  - Comprehensive error handling and logging
  - PubSub event broadcasting for tracking

  ## Usage

      # Start the scheduler (usually in application supervision tree)
      {:ok, pid} = FollowUpScheduler.start_link([])

      # Schedule a follow-up sequence for a prospect
      FollowUpScheduler.schedule_sequence(prospect, :initial_outreach)

      # Cancel pending follow-ups for a prospect
      FollowUpScheduler.cancel_sequence(prospect_id, "initial_outreach")

      # Get status of scheduled follow-ups
      FollowUpScheduler.get_pending_count()

  """

  use GenServer

  import Ecto.Query

  alias Phoenix.PubSub
  alias PrismaticWeb.CustomerDiscovery.EmailService
  alias PrismaticWeb.CustomerDiscovery.FollowUpRules
  alias PrismaticWeb.CustomerDiscovery.LinkedInService
  alias PrismaticWeb.CustomerDiscovery.Prospect
  alias PrismaticWeb.CustomerDiscovery.ScheduledFollowUp
  alias PrismaticWeb.Repo

  require Logger

  @poll_interval_ms 5 * 60 * 1000
  @batch_size 10

  # Client API

  @doc """
  Starts the FollowUpScheduler GenServer.

  ## Options

    - `:poll_interval_ms` - How often to check for due follow-ups (default: 5 minutes)
    - `:batch_size` - Maximum follow-ups to process per batch (default: 10)

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Schedules a follow-up sequence for a prospect.

  ## Parameters

    - `prospect` - %Prospect{} struct
    - `sequence_type` - Atom representing sequence type (e.g., :initial_outreach)

  ## Returns

    - `{:ok, scheduled_count}` - Number of follow-ups scheduled
    - `{:error, reason}` - Failed to schedule

  ## Examples

      iex> schedule_sequence(prospect, :initial_outreach)
      {:ok, 3}  # 3 follow-ups scheduled

  """
  @spec schedule_sequence(term(), term()) :: term()
  def schedule_sequence(%Prospect{} = prospect, sequence_type) when is_atom(sequence_type) do
    GenServer.call(__MODULE__, {:schedule_sequence, prospect, sequence_type}, 30_000)
  end

  @doc """
  Cancels pending follow-ups for a prospect in a specific sequence.

  ## Parameters

    - `prospect_id` - UUID of prospect
    - `sequence_type` - Sequence type to cancel (string or atom)
    - `reason` - Cancellation reason (optional)

  ## Returns

    - `{:ok, cancelled_count}` - Number of follow-ups cancelled
    - `{:error, reason}` - Failed to cancel

  """
  @spec cancel_sequence(term(), term(), term()) :: term()
  def cancel_sequence(prospect_id, sequence_type, reason \\ "manual_cancellation") do
    GenServer.call(__MODULE__, {:cancel_sequence, prospect_id, to_string(sequence_type), reason}, 30_000)
  end

  @doc """
  Cancels all pending follow-ups for a prospect.

  ## Parameters

    - `prospect_id` - UUID of prospect
    - `reason` - Cancellation reason (optional)

  ## Returns

    - `{:ok, cancelled_count}` - Number of follow-ups cancelled
    - `{:error, reason}` - Failed to cancel

  """
  @spec cancel_all_follow_ups(term(), term()) :: term()
  def cancel_all_follow_ups(prospect_id, reason \\ "manual_cancellation") do
    GenServer.call(__MODULE__, {:cancel_all_follow_ups, prospect_id, reason}, 30_000)
  end

  @doc """
  Returns count of pending follow-ups scheduled for future execution.
  """
  @spec get_pending_count() :: {:ok, term()} | {:error, term()}
  def get_pending_count do
    GenServer.call(__MODULE__, :get_pending_count, 30_000)
  end

  @doc """
  Returns statistics about scheduled follow-ups.

  ## Returns

    Map with follow-up statistics:
    - `pending_count` - Number of pending follow-ups
    - `due_count` - Number of follow-ups due for execution
    - `executed_today` - Number executed in last 24 hours
    - `failed_today` - Number failed in last 24 hours

  """
  @spec get_statistics() :: {:ok, term()} | {:error, term()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 30_000)
  end

  @doc """
  Triggers immediate processing of due follow-ups (for testing/debugging).
  """
  @spec process_now() :: term()
  def process_now do
    GenServer.cast(__MODULE__, :process_now)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(opts) do
    :telemetry.execute(
      [:prismatic, :genserver, :init],
      %{system_time: System.system_time()},
      %{module: __MODULE__}
    )

    poll_interval = Keyword.get(opts, :poll_interval_ms, @poll_interval_ms)
    batch_size = Keyword.get(opts, :batch_size, @batch_size)

    state = %{
      poll_interval: poll_interval,
      batch_size: batch_size,
      timer_ref: nil
    }

    # Schedule first processing check
    timer_ref = Process.send_after(self(), :process_due_follow_ups, poll_interval)

    Logger.info("FollowUpScheduler started",
      poll_interval_ms: poll_interval,
      batch_size: batch_size
    )

    {:ok, %{state | timer_ref: timer_ref}}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:schedule_sequence, prospect, sequence_type}, _from, state) do
    sequence_type_str = to_string(sequence_type)

    result =
      case get_sequence_steps(sequence_type, prospect) do
        {:ok, steps} ->
          scheduled_count = schedule_follow_up_steps(prospect, sequence_type_str, steps)
          {:ok, scheduled_count}

        {:error, reason} ->
          {:error, reason}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:cancel_sequence, prospect_id, sequence_type, reason}, _from, state) do
    cancelled_count =
      from(f in ScheduledFollowUp,
        where:
          f.prospect_id == ^prospect_id and
            f.sequence_type == ^sequence_type and
            f.status == "pending",
        limit: 1000
      )
      |> Repo.all()
      |> Enum.reduce(0, fn follow_up, acc ->
        case cancel_follow_up(follow_up, reason) do
          {:ok, _} -> acc + 1
          {:error, _} -> acc
        end
      end)

    Logger.info("Cancelled follow-up sequence",
      prospect_id: prospect_id,
      sequence_type: sequence_type,
      cancelled_count: cancelled_count
    )

    {:reply, {:ok, cancelled_count}, state}
  end

  @impl true
  def handle_call({:cancel_all_follow_ups, prospect_id, reason}, _from, state) do
    cancelled_count =
      from(f in ScheduledFollowUp,
        where: f.prospect_id == ^prospect_id and f.status == "pending",
        limit: 1000
      )
      |> Repo.all()
      |> Enum.reduce(0, fn follow_up, acc ->
        case cancel_follow_up(follow_up, reason) do
          {:ok, _} -> acc + 1
          {:error, _} -> acc
        end
      end)

    Logger.info("Cancelled all follow-ups for prospect",
      prospect_id: prospect_id,
      cancelled_count: cancelled_count
    )

    {:reply, {:ok, cancelled_count}, state}
  end

  @impl true
  def handle_call(:get_pending_count, _from, state) do
    count = Repo.aggregate(from(f in ScheduledFollowUp, where: f.status == "pending"), :count, :id)

    {:reply, count, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    yesterday = DateTime.add(now, -24 * 3600, :second)

    stats = %{
      pending_count: Repo.aggregate(from(f in ScheduledFollowUp, where: f.status == "pending"), :count, :id),
      due_count:
        Repo.aggregate(
          from(f in ScheduledFollowUp, where: f.status == "pending" and f.scheduled_at <= ^now),
          :count,
          :id
        ),
      executed_today:
        Repo.aggregate(
          from(f in ScheduledFollowUp, where: f.status == "executed" and f.executed_at >= ^yesterday),
          :count,
          :id
        ),
      failed_today:
        Repo.aggregate(
          from(f in ScheduledFollowUp, where: f.status == "failed" and f.updated_at >= ^yesterday),
          :count,
          :id
        )
    }

    {:reply, stats, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_cast(:process_now, state) do
    send(self(), :process_due_follow_ups)
    {:noreply, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:process_due_follow_ups, state) do
    # Process due follow-ups
    process_due_follow_ups(state.batch_size)

    # Schedule next processing check
    timer_ref = Process.send_after(self(), :process_due_follow_ups, state.poll_interval)

    {:noreply, %{state | timer_ref: timer_ref}}
  end

  # Private Functions

  defp get_sequence_steps(:initial_outreach, prospect) do
    {:ok, FollowUpRules.get_initial_outreach_sequence(prospect.segment)}
  end

  defp get_sequence_steps(:interview_reminder, _prospect) do
    {:ok, FollowUpRules.get_interview_reminder_sequence()}
  end

  defp get_sequence_steps(:interview_follow_up, _prospect) do
    {:ok, FollowUpRules.get_interview_follow_up_sequence()}
  end

  defp get_sequence_steps(:positive_response, _prospect) do
    {:ok, FollowUpRules.get_positive_response_sequence()}
  end

  defp get_sequence_steps(:interested_response, _prospect) do
    {:ok, FollowUpRules.get_interested_response_sequence()}
  end

  defp get_sequence_steps(unknown_type, _prospect) do
    {:error, {:unknown_sequence_type, unknown_type}}
  end

  defp schedule_follow_up_steps(prospect, sequence_type, steps) do
    base_time = DateTime.truncate(DateTime.utc_now(), :second)

    steps
    |> Enum.with_index(1)
    |> Enum.reduce(0, fn {step, step_number}, acc ->
      scheduled_at = FollowUpRules.calculate_scheduled_time(base_time, step, prospect)

      attrs = %{
        prospect_id: prospect.id,
        sequence_type: sequence_type,
        step_number: step_number,
        scheduled_at: scheduled_at,
        follow_up_type: step.follow_up_type,
        template_id: step.template_id
      }

      case create_scheduled_follow_up(attrs) do
        {:ok, follow_up} ->
          Logger.info("Scheduled follow-up",
            follow_up_id: follow_up.id,
            prospect_id: prospect.id,
            sequence_type: sequence_type,
            step_number: step_number,
            scheduled_at: scheduled_at
          )

          acc + 1

        {:error, changeset} ->
          Logger.error("Failed to schedule follow-up",
            prospect_id: prospect.id,
            sequence_type: sequence_type,
            step_number: step_number,
            errors: inspect(changeset.errors)
          )

          acc
      end
    end)
  end

  defp create_scheduled_follow_up(attrs) do
    attrs
    |> ScheduledFollowUp.create_changeset()
    |> Repo.insert()
  end

  defp process_due_follow_ups(batch_size) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    due_follow_ups =
      Repo.all(
        from(f in ScheduledFollowUp,
          where: f.status == "pending" and f.scheduled_at <= ^now,
          order_by: [asc: f.scheduled_at],
          limit: ^batch_size,
          preload: [:prospect]
        )
      )

    if due_follow_ups != [] do
      Logger.info("Processing due follow-ups", count: length(due_follow_ups))

      Enum.each(due_follow_ups, &execute_follow_up/1)
    end
  end

  defp execute_follow_up(%ScheduledFollowUp{} = follow_up) do
    prospect = follow_up.prospect

    # Check if follow-up should be cancelled based on prospect status
    case FollowUpRules.should_cancel_follow_ups?(prospect) do
      {:cancel, reason} ->
        cancel_follow_up(follow_up, reason)

      :continue ->
        perform_follow_up_action(follow_up)
    end
  end

  defp perform_follow_up_action(%ScheduledFollowUp{follow_up_type: "email"} = follow_up) do
    case EmailService.send_email(follow_up.prospect, follow_up.template_id) do
      {:ok, delivery_info} ->
        mark_follow_up_executed(follow_up, delivery_info)

      {:error, reason} ->
        mark_follow_up_failed(follow_up, inspect(reason))
    end
  end

  defp perform_follow_up_action(%ScheduledFollowUp{follow_up_type: "linkedin"} = follow_up) do
    case LinkedInService.send_connection_request(follow_up.prospect, follow_up.template_id) do
      {:ok, delivery_info} ->
        mark_follow_up_executed(follow_up, delivery_info)

      {:error, reason} ->
        mark_follow_up_failed(follow_up, inspect(reason))
    end
  end

  defp perform_follow_up_action(%ScheduledFollowUp{follow_up_type: type} = follow_up) do
    Logger.warning("Unsupported follow-up type",
      follow_up_id: follow_up.id,
      follow_up_type: type
    )

    mark_follow_up_failed(follow_up, "unsupported_follow_up_type: #{type}")
  end

  defp mark_follow_up_executed(follow_up, delivery_info) do
    case follow_up
         |> ScheduledFollowUp.execute_changeset(delivery_info)
         |> Repo.update() do
      {:ok, updated_follow_up} ->
        Logger.info("Follow-up executed successfully",
          follow_up_id: follow_up.id,
          prospect_id: follow_up.prospect_id,
          follow_up_type: follow_up.follow_up_type
        )

        PubSub.broadcast(
          Prismatic.PubSub,
          "customer_discovery",
          {:follow_up_executed, updated_follow_up, delivery_info}
        )

        {:ok, updated_follow_up}

      {:error, changeset} ->
        Logger.error("Failed to mark follow-up as executed",
          follow_up_id: follow_up.id,
          errors: inspect(changeset.errors)
        )

        {:error, changeset}
    end
  end

  defp mark_follow_up_failed(follow_up, error_message) do
    case follow_up
         |> ScheduledFollowUp.fail_changeset(error_message)
         |> Repo.update() do
      {:ok, updated_follow_up} ->
        Logger.warning("Follow-up failed, retry scheduled",
          follow_up_id: follow_up.id,
          prospect_id: follow_up.prospect_id,
          retry_count: updated_follow_up.retry_count,
          max_retries: updated_follow_up.max_retries,
          status: updated_follow_up.status
        )

        PubSub.broadcast(
          Prismatic.PubSub,
          "customer_discovery",
          {:follow_up_failed, updated_follow_up, error_message}
        )

        {:ok, updated_follow_up}

      {:error, changeset} ->
        Logger.error("Failed to mark follow-up as failed",
          follow_up_id: follow_up.id,
          errors: inspect(changeset.errors)
        )

        {:error, changeset}
    end
  end

  defp cancel_follow_up(follow_up, reason) do
    case follow_up
         |> ScheduledFollowUp.cancel_changeset(reason)
         |> Repo.update() do
      {:ok, updated_follow_up} ->
        Logger.info("Follow-up cancelled",
          follow_up_id: follow_up.id,
          prospect_id: follow_up.prospect_id,
          reason: reason
        )

        PubSub.broadcast(
          Prismatic.PubSub,
          "customer_discovery",
          {:follow_up_cancelled, updated_follow_up, reason}
        )

        {:ok, updated_follow_up}

      {:error, changeset} ->
        Logger.error("Failed to cancel follow-up",
          follow_up_id: follow_up.id,
          errors: inspect(changeset.errors)
        )

        {:error, changeset}
    end
  end
end
