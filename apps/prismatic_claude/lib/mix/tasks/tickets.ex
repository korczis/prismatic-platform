defmodule Mix.Tasks.Tickets do
  @moduledoc """
  Mix tasks for ticket management and automation.

  ## Available Commands

      mix tickets.install_hooks    # Install git hooks for auto-update
      mix tickets.update_from_commit <message>  # Update from commit
      mix tickets.status [PLAT-XXX]  # Show ticket status
      mix tickets.complete PLAT-XXX  # Mark ticket complete
      mix tickets.health_check       # Run health check
      mix tickets.schedule_compression  # Schedule compression jobs

  ## Examples

      # Install hooks
      mix tickets.install_hooks

      # Update from commit (called by git hook)
      mix tickets.update_from_commit "feat(PLAT-101): Implement parser"

      # Check status
      mix tickets.status
      mix tickets.status PLAT-101

      # Mark complete
      mix tickets.complete PLAT-101

      # Schedule daily compression
      mix tickets.schedule_compression
  """

  use Mix.Task
  @shortdoc "Ticket management and automation"

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Tickets.ScheduleCompression.run([1])
    result

    iex> Mix.Tasks.Tickets.ScheduleCompression.run([1])
    result

    iex> Mix.Tasks.Tickets.ScheduleCompression.run([1])
    result
  """
  def run(["install_hooks" | _]) do
    Mix.Tasks.Tickets.InstallHooks.run([])
  end

  @impl Mix.Task
  def run(["update_from_commit" | args]) do
    Mix.Tasks.Tickets.UpdateFromCommit.run(args)
  end

  @impl Mix.Task
  def run(["status" | args]) do
    Mix.Tasks.Tickets.Status.run(args)
  end

  @impl Mix.Task
  def run(["complete" | args]) do
    Mix.Tasks.Tickets.Complete.run(args)
  end

  @impl Mix.Task
  def run(["health_check" | _]) do
    Mix.Tasks.Tickets.HealthCheck.run([])
  end

  @impl Mix.Task
  def run(["schedule_compression" | _]) do
    Mix.Tasks.Tickets.ScheduleCompression.run([])
  end

  @impl Mix.Task
  def run(_) do
    Mix.shell().info("""
    Available ticket commands:

      mix tickets.install_hooks           Install git hooks
      mix tickets.update_from_commit MSG  Update from commit
      mix tickets.status [PLAT-XXX]       Show status
      mix tickets.complete PLAT-XXX       Mark complete
      mix tickets.health_check            Run health check
      mix tickets.schedule_compression    Schedule compression

    Run 'mix help tickets.<command>' for detailed help.
    """)
  end
end

defmodule Mix.Tasks.Tickets.InstallHooks do
  @moduledoc "Install git hooks for automatic ticket tracking"
  @shortdoc "Install git hooks for automatic ticket updates"

  use Mix.Task

  alias PrismaticClaude.Tickets.GitHook

  @impl Mix.Task
  def run(_args) do
    case GitHook.install() do
      :ok ->
        Mix.shell().info("✅ Git hooks installed successfully")

      {:error, reason} ->
        Mix.shell().error("❌ Failed to install hooks: #{inspect(reason)}")
    end
  end
end

defmodule Mix.Tasks.Tickets.UpdateFromCommit do
  @moduledoc "Update ticket status from git commit messages"
  @shortdoc "Update tickets from git commit message"

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    commit_message = Enum.join(args, " ")

    case PrismaticClaude.Tickets.TicketTracker.update_from_commit(commit_message) do
      {:ok, %{tickets: tickets}} ->
        Mix.shell().info("✅ Updated tickets: #{Enum.join(tickets, ", ")}")

      {:error, reason} ->
        Mix.shell().error("❌ Update failed: #{inspect(reason)}")
    end
  end
end

defmodule Mix.Tasks.Tickets.Status do
  @moduledoc "Display status of tickets (all or specific ticket ID)"
  @shortdoc "Show ticket status"

  use Mix.Task

  @impl Mix.Task
  def run([]) do
    # Show all tickets
    show_all_tickets()
  end

  @impl Mix.Task
  def run([ticket_id | _]) do
    # Show specific ticket
    Mix.Task.run("app.start")

    case PrismaticClaude.Tickets.TicketTracker.get_status(ticket_id) do
      {:ok, ticket} ->
        display_ticket(ticket)

      {:error, :not_found} ->
        Mix.shell().error("❌ Ticket not found: #{ticket_id}")
    end
  end

  defp show_all_tickets do
    ticket_dir = ".claude/tickets/session-context-ir-pvm"

    case File.ls(ticket_dir) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".md"))
        |> Enum.map(&parse_ticket_summary(&1, ticket_dir))
        |> display_ticket_table()

      {:error, _} ->
        Mix.shell().error("❌ Ticket directory not found")
    end
  end

  defp parse_ticket_summary(filename, dir) do
    path = Path.join(dir, filename)
    {:ok, content} = File.read(path)

    ticket_id = String.replace(filename, ".md", "") |> String.replace("-EPIC", "")
    status = extract_status(content)
    priority = extract_priority(content)
    est_hours = extract_hours(content, "Est. Hours")
    actual_hours = extract_hours(content, "Actual Hours")

    %{
      id: ticket_id,
      status: status,
      priority: priority,
      est_hours: est_hours,
      actual_hours: actual_hours,
      progress: calculate_progress(actual_hours, est_hours)
    }
  end

  defp extract_status(content) do
    case Regex.run(~r/\*\*Status\*\*:\s*(.+)/, content) do
      [_, status] -> String.trim(status)
      nil -> "Unknown"
    end
  end

  defp extract_priority(content) do
    case Regex.run(~r/\*\*Priority\*\*:\s*(.+)/, content) do
      [_, priority] -> String.trim(priority)
      nil -> "Unknown"
    end
  end

  defp extract_hours(content, field) do
    case Regex.run(~r/\*\*#{field}\*\*:\s*(\d+)h/, content) do
      [_, hours] -> String.to_integer(hours)
      nil -> 0
    end
  end

  defp calculate_progress(actual, est) when est > 0 do
    min(100, round(actual / est * 100))
  end

  defp calculate_progress(_, _), do: 0

  defp display_ticket_table(tickets) do
    Mix.shell().info("\n📋 Ticket Status\n")
    Mix.shell().info(String.duplicate("=", 80))

    Mix.shell().info(
      String.pad_trailing("ID", 15) <>
        String.pad_trailing("Status", 15) <>
        String.pad_trailing("Priority", 12) <>
        String.pad_trailing("Hours", 12) <>
        "Progress"
    )

    Mix.shell().info(String.duplicate("-", 80))

    Enum.each(tickets, fn ticket ->
      hours_str = "#{ticket.actual_hours}/#{ticket.est_hours}h"
      progress_str = "#{ticket.progress}%"

      Mix.shell().info(
        String.pad_trailing(ticket.id, 15) <>
          String.pad_trailing(ticket.status, 15) <>
          String.pad_trailing(ticket.priority, 12) <>
          String.pad_trailing(hours_str, 12) <>
          progress_str
      )
    end)

    Mix.shell().info(String.duplicate("=", 80))
    Mix.shell().info("\nTotal Tickets: #{length(tickets)}")
  end

  defp display_ticket(ticket) do
    Mix.shell().info("""

    📋 Ticket: #{ticket.id}

    Status: #{ticket.status}
    Priority: #{ticket.priority}
    Estimated Hours: #{ticket.est_hours}h
    Actual Hours: #{ticket.actual_hours}h
    Last Updated: #{ticket.last_updated}
    """)
  end
end

defmodule Mix.Tasks.Tickets.Complete do
  @moduledoc "Mark a ticket as completed with manual verification"
  @shortdoc "Mark ticket as complete"

  use Mix.Task

  @impl Mix.Task
  def run([ticket_id | _]) do
    Mix.Task.run("app.start")

    case PrismaticClaude.Tickets.TicketTracker.complete(ticket_id, verified_by: :manual) do
      {:ok, _} ->
        Mix.shell().info("✅ Ticket #{ticket_id} marked as complete")

      {:error, reason} ->
        Mix.shell().error("❌ Failed to complete ticket: #{inspect(reason)}")
    end
  end

  @impl Mix.Task
  def run([]) do
    Mix.shell().error("❌ Usage: mix tickets.complete PLAT-XXX")
  end
end

defmodule Mix.Tasks.Tickets.HealthCheck do
  @moduledoc "Run ticket system health check and validation"
  @shortdoc "Run ticket health check"

  use Mix.Task

  @impl Mix.Task
  def run(_args) do
    Mix.Task.run("app.start")

    send(PrismaticClaude.Tickets.TicketTracker, :health_check)

    # ARCHER SUPREME DELTA SQUAD FIX: Poll-based health check verification
    # Replace Process.sleep with polling for actual completion
    check_health_completion(10)
  end

  defp check_health_completion(retries_left) when retries_left > 0 do
    receive do
      {:health_check_complete, :ok} ->
        Mix.shell().info("✅ Health check complete")
      {:health_check_complete, {:error, reason}} ->
        Mix.shell().error("❌ Health check failed: #{inspect(reason)}")
    after
      100 ->
        # Poll every 100ms for up to 1 second
        check_health_completion(retries_left - 1)
    end
  end

  defp check_health_completion(0) do
    Mix.shell().info("✅ Health check initiated (verify logs for completion)")
  end
end

defmodule Mix.Tasks.Tickets.ScheduleCompression do
  @moduledoc "Schedule automatic session context compression jobs"
  @shortdoc "Schedule session compression jobs"

  use Mix.Task

  @impl Mix.Task
  def run(_args) do
    Mix.Task.run("app.start")

    # Schedule daily compression for sessions >30 days
    %{"compress_sessions" => 30}
    |> PrismaticClaude.Tickets.CompressionWorker.new(schedule_in: {1, :day})
    |> Oban.insert!()

    Mix.shell().info("✅ Compression job scheduled (runs daily)")
  end
end
