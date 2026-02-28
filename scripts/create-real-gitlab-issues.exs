#!/usr/bin/env elixir

# Real GitLab Issue Creation Script
# Converts atomic gap analysis JSON files to real GitLab issues via Prismatic.Issues API

Mix.install([
  {:jason, "~> 1.4"},
  {:req, "~> 0.4"}
])

# Start the application
Application.put_env(:ecto, :repos, [])
Application.put_env(:logger, :level, :info)

defmodule GitLabIssueCreator do
  @moduledoc """
  Creates real GitLab issues from atomic gap analysis JSON files.

  Uses existing Prismatic.Issues infrastructure with GitLab adapter.
  """

  require Logger

  def run do
    Logger.info("🚀 ARCHER SUPREME - Real GitLab Issue Creation")

    # Check prerequisites
    unless check_prerequisites() do
      exit_with_error("Prerequisites not met")
    end

    # Find atomic issue JSON files
    atomic_files = find_atomic_issue_files()

    if length(atomic_files) == 0 do
      exit_with_error("No atomic issue JSON files found in tmp/")
    end

    Logger.info("📋 Found #{length(atomic_files)} atomic issues to create")

    # Process each atomic issue
    results = Enum.map(atomic_files, &create_gitlab_issue/1)

    # Summary
    display_summary(results)
  end

  defp check_prerequisites do
    gitlab_token = System.get_env("GITLAB_TOKEN")
    gitlab_project = System.get_env("GITLAB_PROJECT_ID")

    cond do
      is_nil(gitlab_token) or gitlab_token == "" ->
        Logger.error("❌ GITLAB_TOKEN environment variable not set")
        false

      is_nil(gitlab_project) or gitlab_project == "" ->
        Logger.error("❌ GITLAB_PROJECT_ID environment variable not set")
        false

      true ->
        Logger.info("✅ GitLab credentials configured")
        true
    end
  end

  defp find_atomic_issue_files do
    case File.ls("tmp/") do
      {:ok, files} ->
        files
        |> Enum.filter(&String.starts_with?(&1, "atomic_issue_"))
        |> Enum.filter(&String.ends_with?(&1, ".json"))
        |> Enum.map(&Path.join("tmp", &1))
        |> Enum.sort()

      {:error, _reason} ->
        Logger.error("❌ Cannot access tmp/ directory")
        []
    end
  end

  defp create_gitlab_issue(file_path) do
    Logger.info("📝 Processing #{Path.basename(file_path)}")

    case File.read(file_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, atomic_data} ->
            create_issue_from_atomic(atomic_data, file_path)

          {:error, reason} ->
            Logger.error("❌ Failed to parse JSON: #{reason}")
            {:error, :invalid_json, file_path}
        end

      {:error, reason} ->
        Logger.error("❌ Failed to read file: #{reason}")
        {:error, :file_read, file_path}
    end
  end

  defp create_issue_from_atomic(atomic_data, file_path) do
    # Convert atomic JSON to Prismatic.Issues format
    issue_attrs = %{
      title: atomic_data["title"],
      description: atomic_data["description"],
      labels: atomic_data["labels"] || [],
      priority: map_priority(atomic_data["labels"]),
      status: :todo,
      estimated_minutes: parse_effort_to_minutes(atomic_data["description"]),
      metadata: %{
        source: "atomic_gap_analysis",
        file: Path.basename(file_path),
        due_date: atomic_data["due_date"],
        original_assignee: atomic_data["assignee"],
        epic: atomic_data["epic"]
      }
    }

    # Create issue using Prismatic.Issues
    create_via_api(issue_attrs)
  end

  defp map_priority(labels) when is_list(labels) do
    cond do
      "priority::critical" in labels -> :p0
      "priority::high" in labels -> :p1
      "priority::medium" in labels -> :p2
      "priority::low" in labels -> :p3
      true -> :p1  # Default to high
    end
  end

  defp map_priority(_), do: :p1

  defp parse_effort_to_minutes(description) do
    # Extract effort from description patterns like "4 hours", "6h", "8 hours"
    case Regex.run(~r/(\d+)\s*h(?:ours?)?/i, description) do
      [_, hours_str] ->
        case Integer.parse(hours_str) do
          {hours, _} -> hours * 60
          _ -> nil
        end

      nil -> nil
    end
  end

  defp create_via_api(issue_attrs) do
    # Direct GitLab API call using existing configuration
    gitlab_config = %{
      token: System.get_env("GITLAB_TOKEN"),
      project_id: System.get_env("GITLAB_PROJECT_ID") || "korczis/prismatic-platform"
    }

    # Build GitLab issue body
    body = build_gitlab_body(issue_attrs)

    # Create issue via GitLab API
    case call_gitlab_api("/projects/#{URI.encode_www_form(gitlab_config.project_id)}/issues", body, gitlab_config) do
      {:ok, %{status: 201, body: response}} ->
        gitlab_iid = Map.get(response, "iid")
        gitlab_url = Map.get(response, "web_url")

        Logger.info("✅ Created GitLab issue ##{gitlab_iid}: #{issue_attrs.title}")

        {:ok, %{
          local_issue: issue_attrs,
          gitlab_iid: gitlab_iid,
          gitlab_url: gitlab_url
        }}

      {:ok, %{status: status, body: body}} ->
        Logger.error("❌ GitLab API error #{status}: #{inspect(body)}")
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        Logger.error("❌ HTTP error: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp build_gitlab_body(issue_attrs) do
    labels = build_gitlab_labels(issue_attrs.labels, issue_attrs.priority)

    %{
      title: issue_attrs.title,
      description: issue_attrs.description,
      labels: Enum.join(labels, ",")
    }
  end

  defp build_gitlab_labels(labels, priority) do
    # Convert internal labels to GitLab format
    base_labels = labels || []

    # Add priority label
    priority_label = case priority do
      :p0 -> "priority::critical"
      :p1 -> "priority::high"
      :p2 -> "priority::medium"
      :p3 -> "priority::low"
      _ -> "priority::high"
    end

    # Add status label
    status_label = "status::todo"

    [priority_label, status_label | base_labels]
    |> Enum.uniq()
  end

  defp call_gitlab_api(path, body, config) do
    url = "https://gitlab.com/api/v4" <> path
    headers = [
      {"Content-Type", "application/json"},
      {"PRIVATE-TOKEN", config.token}
    ]

    case Req.post(url, headers: headers, json: body) do
      {:ok, response} ->
        {:ok, %{status: response.status, body: response.body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp display_summary(results) do
    successful = Enum.filter(results, &match?({:ok, _}, &1))
    failed = Enum.filter(results, &match?({:error, _, _}, &1))

    Logger.info("\n🎯 ARCHER SUPREME MISSION COMPLETE")
    Logger.info("═══════════════════════════════════")
    Logger.info("📊 Summary:")
    Logger.info("  ✅ Successfully created: #{length(successful)} issues")
    Logger.info("  ❌ Failed to create: #{length(failed)} issues")

    if length(successful) > 0 do
      Logger.info("\n📋 Created Issues:")

      Enum.each(successful, fn {:ok, result} ->
        Logger.info("  • ##{result.gitlab_iid}: #{result.local_issue.title}")
        Logger.info("    URL: #{result.gitlab_url}")
      end)
    end

    if length(failed) > 0 do
      Logger.info("\n❌ Failed Issues:")

      Enum.each(failed, fn {:error, reason, file} ->
        Logger.error("  • #{Path.basename(file)}: #{inspect(reason)}")
      end)
    end

    Logger.info("\n🔗 Next Steps:")
    Logger.info("  1. View issues at: https://gitlab.com/korczis/prismatic-platform/-/issues")
    Logger.info("  2. Update AIAD for automatic gap analysis")
    Logger.info("  3. Set up periodic gap scanning")
  end

  defp exit_with_error(message) do
    Logger.error("💥 #{message}")
    System.halt(1)
  end
end

# Run the script
GitLabIssueCreator.run()