defmodule Mix.Tasks.Kernel.Adr do
  @moduledoc """
  Mix task to manage Architecture Decision Records (ADRs).

  This task provides functionality to list, view, and manage ADRs created
  by the Prismatic Self-Healing Kernel. It integrates with the ADR system
  to provide command-line access to ADR operations.

  ## Usage

      mix kernel.adr                     # List all ADRs
      mix kernel.adr list                # List all ADRs
      mix kernel.adr show ADR_ID         # Show specific ADR
      mix kernel.adr --recent            # Show recent ADRs
      mix kernel.adr --status STATUS     # Filter by status

  ## Options

  - `--recent` - Show only recent ADRs (last 10)
  - `--status` - Filter by status (proposed, accepted, superseded, etc.)
  - `--format` - Output format (table, json, markdown)

  ## Examples

      # List all ADRs
      mix kernel.adr

      # Show specific ADR
      mix kernel.adr show ADR-0001

      # Show recent ADRs
      mix kernel.adr --recent

      # Filter by status
      mix kernel.adr --status accepted

  """

  use Mix.Task

  require Logger

  alias PrismaticKernel.ADR.Manager

  @shortdoc "Manage Architecture Decision Records"

  @switches [
    recent: :boolean,
    status: :string,
    format: :string,
    help: :boolean
  ]

  @aliases [
    r: :recent,
    s: :status,
    f: :format,
    h: :help
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, args} = OptionParser.parse!(args, switches: @switches, aliases: @aliases)

    if Map.get(opts, :help) do
      print_help()
      :ok
    end

    # Start the application if not already started
    Mix.Task.run("app.start")

    case args do
      [] ->
        list_adrs(opts)

      ["list"] ->
        list_adrs(opts)

      ["show", adr_id] ->
        show_adr(adr_id, opts)

      _ ->
        Mix.shell().error("Invalid arguments. Use --help for usage information.")
        exit({:shutdown, 1})
    end
  end

  defp list_adrs(opts) do
    limit = if Map.get(opts, :recent), do: 10, else: 50
    status_filter = parse_status(Map.get(opts, :status))
    format = Map.get(opts, :format) || "table"

    list_opts = [limit: limit]
    list_opts = if status_filter, do: Keyword.put(list_opts, :status, status_filter), else: list_opts

    adrs = Manager.list_adrs(list_opts)

    if Enum.empty?(adrs) do
      Mix.shell().info("No ADRs found")
    else
      case format do
        "json" -> output_json(adrs)
        "markdown" -> output_markdown(adrs)
        _ -> output_table(adrs)
      end
    end
  end

  defp show_adr(adr_id, opts) do
    case Manager.get_adr(adr_id) do
      {:ok, adr} ->
        format = Map.get(opts, :format) || "markdown"

        case format do
          "json" -> output_json([adr])
          _ -> output_adr_detail(adr)
        end

      {:error, :not_found} ->
        Mix.shell().error("ADR not found: #{adr_id}")
        exit({:shutdown, 1})
    end
  end

  defp output_table(adrs) do
    Mix.shell().info("Architecture Decision Records:")
    Mix.shell().info("")
    Mix.shell().info(String.pad_trailing("ID", 12) <>
                     String.pad_trailing("Status", 12) <>
                     String.pad_trailing("Title", 50) <>
                     "Created")
    Mix.shell().info(String.duplicate("-", 80))

    Enum.each(adrs, fn adr ->
      created = Calendar.strftime(adr.created_at, "%Y-%m-%d-%H-%M-%S")
      title = String.slice(adr.title, 0, 47)
      title = if String.length(adr.title) > 47, do: title <> "...", else: title

      Mix.shell().info(String.pad_trailing(adr.id, 12) <>
                       String.pad_trailing(format_status(adr.status), 12) <>
                       String.pad_trailing(title, 50) <>
                       created)
    end)
  end

  defp output_adr_detail(adr) do
    Mix.shell().info("# #{adr.number}. #{adr.title}")
    Mix.shell().info("")
    Mix.shell().info("**Status**: #{format_status(adr.status)}")
    Mix.shell().info("**Date**: #{Calendar.strftime(adr.created_at, "%Y-%m-%d-%H-%M-%S")}")
    Mix.shell().info("**Author**: #{adr.author}")

    if adr.operation_id do
      Mix.shell().info("**Operation ID**: #{adr.operation_id}")
    end

    Mix.shell().info("")
    Mix.shell().info(adr.context)
    Mix.shell().info("")
    Mix.shell().info(adr.decision)
    Mix.shell().info("")
    Mix.shell().info(adr.consequences)
    Mix.shell().info("")
    Mix.shell().info(adr.alternatives)
  end

  defp output_json(adrs) do
    json = Jason.encode!(adrs, pretty: true)
    Mix.shell().info(json)
  end

  defp output_markdown(adrs) do
    Enum.each(adrs, fn adr ->
      Mix.shell().info("## #{adr.number}. #{adr.title}")
      Mix.shell().info("")
      Mix.shell().info("- **Status**: #{format_status(adr.status)}")
      Mix.shell().info("- **Created**: #{Calendar.strftime(adr.created_at, "%Y-%m-%d-%H-%M-%S")}")
      Mix.shell().info("- **Author**: #{adr.author}")
      Mix.shell().info("")
    end)
  end

  defp parse_status(nil), do: nil
  defp parse_status("proposed"), do: :proposed
  defp parse_status("accepted"), do: :accepted
  defp parse_status("superseded"), do: :superseded
  defp parse_status("deprecated"), do: :deprecated
  defp parse_status("rejected"), do: :rejected
  defp parse_status(invalid) do
    Mix.shell().error("Invalid status: #{invalid}")
    Mix.shell().info("Valid statuses: proposed, accepted, superseded, deprecated, rejected")
    exit({:shutdown, 1})
  end

  defp format_status(:proposed), do: "Proposed"
  defp format_status(:accepted), do: "Accepted"
  defp format_status(:superseded), do: "Superseded"
  defp format_status(:deprecated), do: "Deprecated"
  defp format_status(:rejected), do: "Rejected"
  defp format_status(status), do: String.capitalize(to_string(status))

  defp print_help do
    Mix.shell().info("""
    mix kernel.adr - Manage Architecture Decision Records

    Usage:
        mix kernel.adr [COMMAND] [options]

    Commands:
        list              List all ADRs (default)
        show ADR_ID       Show specific ADR details

    Options:
        --recent          Show only recent ADRs (last 10)
        --status STATUS   Filter by status
        --format FORMAT   Output format (table, json, markdown)
        --help            Show this help

    Examples:
        mix kernel.adr                           # List all ADRs
        mix kernel.adr show ADR-0001             # Show specific ADR
        mix kernel.adr --recent                  # Show recent ADRs
        mix kernel.adr --status accepted         # Filter by status
        mix kernel.adr --format json             # JSON output
    """)
  end
end
