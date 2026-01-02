defmodule PrismaticClaude.Tickets.TicketTracker do
  @moduledoc """
  Automatic ticket tracking and updating system.

  Integrates with:
  - Oban for background job processing
  - Mycelium for system-wide communication
  - Git hooks for commit-based updates
  - Session context for progress tracking

  ## Features

  - Automatic ticket updates on git commits (mentions PLAT-XXX)
  - Progress tracking via file creation/modification
  - Status updates via test results
  - Mycelium broadcast of ticket changes
  - Oban-scheduled health checks

  ## Usage

      # Auto-update ticket on commit
      TicketTracker.update_from_commit("feat(PLAT-101): Implement parser")

      # Update ticket progress
      TicketTracker.update_progress("PLAT-101", files_created: 3, tests_passing: 12)

      # Mark ticket complete
      TicketTracker.complete("PLAT-101", verified_by: :quality_gates)
  """

  use GenServer
  require Logger

  @ticket_dir ".claude/tickets/session-context-ir-pvm"

  # Client API

  @doc """
  Starts the ticket tracker GenServer.
  """
  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

    iex> PrismaticClaude.Tickets.TicketTracker.start_link(arg_1)
    result

    iex> PrismaticClaude.Tickets.TicketTracker.start_link(arg_2)
    result

    iex> PrismaticClaude.Tickets.TicketTracker.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Updates ticket based on git commit message.

  Extracts ticket IDs from commit message and updates progress.

  ## Examples

      iex> TicketTracker.update_from_commit("feat(PLAT-101): Implement parser")
      {:ok, %{ticket: "PLAT-101", status: :updated}}

      iex> TicketTracker.update_from_commit("docs: Update README")
      {:ok, %{tickets: []}}
  """
  @spec update_from_commit(commit_message :: String.t()) ::
          {:ok, map()} | {:error, term()}
  def update_from_commit(commit_message) do
    GenServer.call(__MODULE__, {:update_from_commit, commit_message}, 30_000)
  end

  @doc """
  Updates ticket progress metrics.

  ## Examples

      iex> TicketTracker.update_progress("PLAT-101",
      ...>   files_created: 3,
      ...>   tests_passing: 12,
      ...>   coverage: 95.5
      ...> )
      {:ok, %{ticket: "PLAT-101", progress: 60}}
  """
  @spec update_progress(ticket_id :: String.t(), metrics :: keyword()) ::
          {:ok, map()} | {:error, term()}
  def update_progress(ticket_id, metrics) do
    GenServer.call(__MODULE__, {:update_progress, ticket_id, metrics}, 30_000)
  end

  @doc """
  Marks ticket as complete after verification.

  ## Examples

      iex> TicketTracker.complete("PLAT-101",
      ...>   verified_by: :quality_gates,
      ...>   merged_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      ...> )
      {:ok, %{ticket: "PLAT-101", status: :complete}}
  """
  @spec complete(ticket_id :: String.t(), opts :: keyword()) ::
          {:ok, map()} | {:error, term()}
  def complete(ticket_id, opts \\ []) do
    GenServer.call(__MODULE__, {:complete, ticket_id, opts}, 30_000)
  end

  @doc """
  Gets current ticket status.
  """
  @spec get_status(ticket_id :: String.t()) :: {:ok, map()} | {:error, :not_found}
  @doc """
  Gets status given ticket id.

    iex> PrismaticClaude.Tickets.TicketTracker.get_status("id_1")
    {:ok, result}

    iex> PrismaticClaude.Tickets.TicketTracker.get_status("id_2")
    {:ok, result}

    iex> PrismaticClaude.Tickets.TicketTracker.get_status("id_3")
    {:ok, result}
  """
  def get_status(ticket_id) do
    GenServer.call(__MODULE__, {:get_status, ticket_id}, 30_000)
  end

  @doc """
  Broadcasts ticket update via Mycelium.
  """
  @spec broadcast_update(ticket_id :: String.t(), update :: map()) :: :ok
  @doc """
  Executes broadcast update.

    iex> PrismaticClaude.Tickets.TicketTracker.broadcast_update("id_1", ~D[2024-01-01])
    result

    iex> PrismaticClaude.Tickets.TicketTracker.broadcast_update("id_2", ~D[2024-01-02])
    result

    iex> PrismaticClaude.Tickets.TicketTracker.broadcast_update("id_3", ~D[2024-01-03])
    result
  """
  def broadcast_update(ticket_id, update) do
    GenServer.cast(__MODULE__, {:broadcast, ticket_id, update})
  end

  # Server Callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticClaude.Tickets.TicketTracker.init([])
    result

    iex> PrismaticClaude.Tickets.TicketTracker.init([])
    result

    iex> PrismaticClaude.Tickets.TicketTracker.init([])
    result
  """
  def init(_opts) do
    # Load all tickets into state
    tickets = load_all_tickets()

    # Schedule periodic health check via Oban
    schedule_health_check()

    state = %{
      tickets: tickets,
      watchers: %{},
      last_update: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    Logger.info("[TicketTracker] Initialized with #{map_size(tickets)} tickets")

    {:ok, state}
  end

  @impl true
  def handle_call({:update_from_commit, commit_message}, _from, state) do
    ticket_ids = extract_ticket_ids(commit_message)

    results =
      Enum.map(ticket_ids, fn ticket_id ->
        case update_ticket_from_commit(ticket_id, commit_message, state) do
          {:ok, updated_ticket} ->
            # Broadcast via Mycelium
            broadcast_to_mycelium(ticket_id, :commit_update, updated_ticket)
            {:ok, ticket_id}

          {:error, reason} ->
            Logger.warning("[TicketTracker] Failed to update #{ticket_id}: #{inspect(reason)}")
            {:error, {ticket_id, reason}}
        end
      end)

    new_state = reload_tickets(state)

    {:reply, {:ok, %{tickets: ticket_ids, results: results}}, new_state}
  end

  @impl true
  def handle_call({:update_progress, ticket_id, metrics}, _from, state) do
    case update_ticket_progress(ticket_id, metrics, state) do
      {:ok, updated_ticket} ->
        # Broadcast via Mycelium
        broadcast_to_mycelium(ticket_id, :progress_update, updated_ticket)

        new_state = reload_tickets(state)
        {:reply, {:ok, updated_ticket}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:complete, ticket_id, opts}, _from, state) do
    case complete_ticket(ticket_id, opts, state) do
      {:ok, completed_ticket} ->
        # Broadcast via Mycelium
        broadcast_to_mycelium(ticket_id, :completion, completed_ticket)

        new_state = reload_tickets(state)
        {:reply, {:ok, completed_ticket}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_status, ticket_id}, _from, state) do
    case Map.get(state.tickets, ticket_id) do
      nil -> {:reply, {:error, :not_found}, state}
      ticket -> {:reply, {:ok, ticket}, state}
    end
  end

  @impl true
  def handle_cast({:broadcast, ticket_id, update}, state) do
    broadcast_to_mycelium(ticket_id, :manual_update, update)
    {:noreply, state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticClaude.Tickets.TicketTracker.handle_info(:value, %{})
    result

    iex> PrismaticClaude.Tickets.TicketTracker.handle_info(:value, %{})
    result

    iex> PrismaticClaude.Tickets.TicketTracker.handle_info(:value, %{})
    result
  """
  def handle_info(:health_check, state) do
    # Verify all tickets are in valid state
    issues = run_health_check(state.tickets)

    if issues != [] do
      Logger.warning("[TicketTracker] Health check found issues: #{inspect(issues)}")
    end

    # Reschedule health check via Oban
    schedule_health_check()

    {:noreply, state}
  end

  # Private Functions

  defp load_all_tickets do
    case File.ls(@ticket_dir) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".md"))
        |> Enum.map(&load_ticket/1)
        |> Enum.reject(&is_nil/1)
        |> Map.new(fn ticket -> {ticket.id, ticket} end)

      {:error, _} ->
        %{}
    end
  end

  defp load_ticket(filename) do
    path = Path.join(@ticket_dir, filename)

    case File.read(path) do
      {:ok, content} ->
        parse_ticket_metadata(content, filename)

      {:error, _} ->
        nil
    end
  end

  defp parse_ticket_metadata(content, filename) do
    # Extract ticket ID from filename
    ticket_id =
      filename
      |> String.replace(".md", "")
      |> String.replace("-EPIC", "")

    # Parse metadata from markdown
    status = extract_field(content, "Status")
    priority = extract_field(content, "Priority")
    est_hours = extract_field(content, "Est. Hours")
    actual_hours = extract_field(content, "Actual Hours")

    %{
      id: ticket_id,
      filename: filename,
      status: parse_status(status),
      priority: parse_priority(priority),
      est_hours: parse_hours(est_hours),
      actual_hours: parse_hours(actual_hours),
      last_updated: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp extract_field(content, field_name) do
    case Regex.run(~r/\*\*#{field_name}\*\*:\s*(.+)/, content) do
      [_, value] -> String.trim(value)
      nil -> nil
    end
  end

  defp parse_status(nil), do: :pending
  defp parse_status("Pending"), do: :pending
  defp parse_status("In Progress"), do: :in_progress
  defp parse_status("Review"), do: :review
  defp parse_status("Testing"), do: :testing
  defp parse_status("Complete"), do: :complete
  defp parse_status(_), do: :unknown

  defp parse_priority(nil), do: :p2
  defp parse_priority("P0" <> _), do: :p0
  defp parse_priority("P1" <> _), do: :p1
  defp parse_priority("P2" <> _), do: :p2
  defp parse_priority(_), do: :p2

  defp parse_hours(nil), do: 0
  defp parse_hours(hours_str) do
    case Regex.run(~r/(\d+)/, hours_str) do
      [_, num] -> String.to_integer(num)
      nil -> 0
    end
  end

  defp extract_ticket_ids(commit_message) do
    Regex.scan(~r/PLAT-\d+/, commit_message)
    |> Enum.map(fn [ticket_id] -> ticket_id end)
    |> Enum.uniq()
  end

  defp update_ticket_from_commit(ticket_id, commit_message, state) do
    with {:ok, ticket} <- get_ticket(ticket_id, state),
         {:ok, updated_content} <- add_commit_to_ticket(ticket, commit_message) do
      write_ticket(ticket_id, updated_content)
      {:ok, %{ticket | last_updated: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}}
    end
  end

  defp update_ticket_progress(ticket_id, metrics, state) do
    with {:ok, ticket} <- get_ticket(ticket_id, state),
         {:ok, updated_content} <- update_ticket_metrics(ticket, metrics) do
      write_ticket(ticket_id, updated_content)
      {:ok, %{ticket | last_updated: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}}
    end
  end

  defp complete_ticket(ticket_id, opts, state) do
    with {:ok, ticket} <- get_ticket(ticket_id, state),
         {:ok, updated_content} <- mark_ticket_complete(ticket, opts) do
      write_ticket(ticket_id, updated_content)
      updated_time = DateTime.utc_now() |> DateTime.truncate(:second)
      {:ok, %{ticket | status: :complete, last_updated: updated_time}}
    end
  end

  defp get_ticket(ticket_id, state) do
    case Map.get(state.tickets, ticket_id) do
      nil -> {:error, :not_found}
      ticket -> {:ok, ticket}
    end
  end

  defp add_commit_to_ticket(ticket, commit_message) do
    path = Path.join(@ticket_dir, ticket.filename)

    case File.read(path) do
      {:ok, content} ->
        updated =
          content
          |> add_to_changelog(commit_message)
          |> increment_actual_hours(0.5)
          |> update_status_if_needed()

        {:ok, updated}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp update_ticket_metrics(ticket, metrics) do
    path = Path.join(@ticket_dir, ticket.filename)

    case File.read(path) do
      {:ok, content} ->
        updated =
          content
          |> add_metrics_to_changelog(metrics)
          |> calculate_progress(metrics)

        {:ok, updated}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp mark_ticket_complete(ticket, opts) do
    path = Path.join(@ticket_dir, ticket.filename)

    case File.read(path) do
      {:ok, content} ->
        updated =
          content
          |> update_status("Complete")
          |> add_completion_to_changelog(opts)
          |> update_timestamp()

        {:ok, updated}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp write_ticket(ticket_id, content) do
    # Find filename for ticket
    filename =
      case Regex.run(~r/PLAT-\d+/, ticket_id) do
        [id] -> "#{id}.md"
        nil -> "#{ticket_id}.md"
      end

    path = Path.join(@ticket_dir, filename)
    File.write(path, content)
  end

  defp add_to_changelog(content, commit_message) do
    date = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second) |> DateTime.to_date() |> Date.to_string()
    changelog_entry = "| #{date} | Commit: #{String.slice(commit_message, 0, 60)} | Claude |"

    String.replace(
      content,
      ~r/(## Change Log.*?\|.*?\|.*?\|.*?\|)/s,
      "\\1\n#{changelog_entry}"
    )
  end

  defp add_metrics_to_changelog(content, metrics) do
    date = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second) |> DateTime.to_date() |> Date.to_string()
    metrics_str = inspect(metrics, limit: 50)
    changelog_entry = "| #{date} | Progress: #{metrics_str} | Claude |"

    String.replace(
      content,
      ~r/(## Change Log.*?\|.*?\|.*?\|.*?\|)/s,
      "\\1\n#{changelog_entry}"
    )
  end

  defp add_completion_to_changelog(content, opts) do
    date = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second) |> DateTime.to_date() |> Date.to_string()
    verified_by = Keyword.get(opts, :verified_by, "unknown")
    changelog_entry = "| #{date} | Completed (verified by: #{verified_by}) | Claude |"

    String.replace(
      content,
      ~r/(## Change Log.*?\|.*?\|.*?\|.*?\|)/s,
      "\\1\n#{changelog_entry}"
    )
  end

  defp increment_actual_hours(content, hours) do
    Regex.replace(
      ~r/\*\*Actual Hours\*\*:\s*(\d+)h/,
      content,
      fn _, current ->
        current_hours = String.to_integer(current)
        new_hours = current_hours + hours
        "**Actual Hours**: #{new_hours}h"
      end
    )
  end

  defp update_status(content, new_status) do
    Regex.replace(
      ~r/\*\*Status\*\*:\s*.+/,
      content,
      "**Status**: #{new_status}"
    )
  end

  defp update_status_if_needed(content) do
    # If status is "Pending", update to "In Progress"
    if content =~ ~r/\*\*Status\*\*:\s*Pending/ do
      update_status(content, "In Progress")
    else
      content
    end
  end

  defp calculate_progress(content, _metrics) do
    # Calculate progress percentage based on metrics
    # This is a simplified version
    content
  end

  defp update_timestamp(content) do
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second) |> DateTime.to_date() |> Date.to_string()

    Regex.replace(
      ~r/\*\*Updated\*\*:\s*.+/,
      content,
      "**Updated**: #{now}"
    )
  end

  defp broadcast_to_mycelium(ticket_id, event_type, data) do
    # Broadcast to Mycelium network
    _message = %{
      source: :ticket_tracker,
      ticket_id: ticket_id,
      event: event_type,
      data: data,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    # NOTE: DirectChannel.broadcast/2 doesn't exist - only send/5 is available
    # Commenting out until proper DirectChannel.send/5 integration is implemented
    # See: apps/prismatic/lib/prismatic/mycelium/direct_channel.ex for API
    #
    # case Code.ensure_loaded?(Prismatic.Mycelium.DirectChannel) do
    #   true ->
    #     try do
    #       Prismatic.Mycelium.DirectChannel.broadcast("tickets", message)
    #     rescue
    #       e ->
    #         Logger.warning("[TicketTracker] Mycelium broadcast failed: #{inspect(e)}")
    #     end
    #
    #   false ->
    #     Logger.debug("[TicketTracker] Mycelium not available, skipping broadcast")
    # end

    Logger.debug("[TicketTracker] Ticket event: #{event_type} for #{ticket_id}")
  end

  defp reload_tickets(state) do
    %{state | tickets: load_all_tickets(), last_update: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}
  end

  defp run_health_check(tickets) do
    tickets
    |> Enum.flat_map(fn {id, ticket} ->
      issues = []

      issues =
        if ticket.actual_hours > ticket.est_hours * 1.5 do
          ["#{id}: Actual hours (#{ticket.actual_hours}) exceed estimate by 50%" | issues]
        else
          issues
        end

      issues =
        if ticket.status == :in_progress &&
             DateTime.diff(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), ticket.last_updated, :day) > 7 do
          ["#{id}: In progress for >7 days without update" | issues]
        else
          issues
        end

      issues
    end)
  end

  defp schedule_health_check do
    # Schedule health check via Oban every 6 hours
    %{ticket_tracker_health: :check}
    |> PrismaticClaude.Tickets.HealthCheckWorker.new(schedule_in: {6, :hours})
    |> Oban.insert()
  end
end
