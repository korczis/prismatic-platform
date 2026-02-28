#!/usr/bin/env elixir

# Convert Atomic Issues to Prismatic Issues System
# Creates issues in the system that can then be synced to GitLab

defmodule AtomicIssueConverter do
  @moduledoc """
  Converts atomic gap analysis JSON files to Prismatic.Issues format
  """

  def run do
    # Start the application first
    {:ok, _} = Application.ensure_all_started(:prismatic)

    IO.puts("🚀 Converting Atomic Issues to Prismatic.Issues")

    # Find atomic issue files
    atomic_files = find_atomic_files()

    # Convert each file
    results = Enum.map(atomic_files, &convert_atomic_file/1)

    # Display summary
    display_results(results)

    # Now sync to GitLab
    IO.puts("\n🔄 Syncing to GitLab...")
    sync_to_gitlab()
  end

  defp find_atomic_files do
    "tmp/atomic_issue_*.json"
    |> Path.wildcard()
    |> Enum.sort()
  end

  defp convert_atomic_file(file_path) do
    IO.puts("📝 Converting #{Path.basename(file_path)}")

    with {:ok, content} <- File.read(file_path),
         {:ok, data} <- Jason.decode(content) do

      issue_attrs = %{
        title: data["title"],
        description: data["description"],
        labels: extract_labels(data["labels"]),
        priority: extract_priority(data["labels"]),
        estimated_minutes: extract_effort_minutes(data["description"]),
        metadata: %{
          source: "atomic_gap_analysis",
          file: Path.basename(file_path),
          due_date: data["due_date"]
        }
      }

      # Create issue (this will create a temporary text representation)
      issue_text = format_as_markdown_issue(issue_attrs)

      # Extract using the Issues system
      case Prismatic.Issues.extract(issue_text, source: "atomic_gap_analysis") do
        {:ok, [issue]} ->
          IO.puts("✅ Created issue: #{issue.title}")
          {:ok, issue}

        {:ok, issues} when length(issues) > 1 ->
          IO.puts("⚠️  Created multiple issues from #{Path.basename(file_path)}")
          {:ok, hd(issues)}

        {:error, reason} ->
          IO.puts("❌ Failed: #{inspect(reason)}")
          {:error, reason}
      end
    else
      error ->
        IO.puts("❌ Failed to process #{Path.basename(file_path)}: #{inspect(error)}")
        error
    end
  end

  defp extract_labels(labels) when is_list(labels) do
    labels
    |> Enum.reject(&is_nil/1)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp extract_labels(_), do: []

  defp extract_priority(labels) when is_list(labels) do
    cond do
      "priority::critical" in labels -> :p0
      "priority::high" in labels -> :p1
      "priority::medium" in labels -> :p2
      "priority::low" in labels -> :p3
      true -> :p1
    end
  end

  defp extract_priority(_), do: :p1

  defp extract_effort_minutes(description) when is_binary(description) do
    case Regex.run(~r/(\d+)\s*h(?:ours?)?/i, description) do
      [_, hours_str] ->
        case Integer.parse(hours_str) do
          {hours, _} -> hours * 60
          _ -> nil
        end

      nil -> nil
    end
  end

  defp extract_effort_minutes(_), do: nil

  defp format_as_markdown_issue(attrs) do
    """
    # #{attrs.title}

    #{attrs.description}

    **Priority**: #{attrs.priority}
    **Labels**: #{Enum.join(attrs.labels, ", ")}
    **Effort**: #{attrs.estimated_minutes || "TBD"} minutes
    """
  end

  defp display_results(results) do
    successful = Enum.filter(results, &match?({:ok, _}, &1))
    failed = Enum.filter(results, &match?({:error, _}, &1))

    IO.puts("\n📊 Conversion Results:")
    IO.puts("  ✅ Successful: #{length(successful)}")
    IO.puts("  ❌ Failed: #{length(failed)}")

    if length(successful) > 0 do
      IO.puts("\n✅ Created Issues:")
      Enum.each(successful, fn {:ok, issue} ->
        IO.puts("  • #{issue.hierarchical_id}: #{issue.title}")
      end)
    end
  end

  defp sync_to_gitlab do
    case Prismatic.Issues.sync(:gitlab) do
      {:ok, results} ->
        IO.puts("✅ GitLab Sync Complete:")
        IO.puts("  Created: #{results.created}")
        IO.puts("  Updated: #{results.updated}")
        IO.puts("  Closed: #{results.closed}")

        if results.errors != [] do
          IO.puts("  Errors: #{length(results.errors)}")
        end

      {:error, reason} ->
        IO.puts("❌ GitLab sync failed: #{inspect(reason)}")
    end
  end
end

# Run if this is the main script
if __ENV__.file == System.argv() |> hd do
  AtomicIssueConverter.run()
end