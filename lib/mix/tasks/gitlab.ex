defmodule Mix.Tasks.Gitlab do
  @moduledoc """
  GitLab CI/CD integration tasks for pipeline management and deployment automation.

  ## Available Tasks

  ### Pipeline Management

      mix gitlab.status [branch]              # Show latest pipeline status
      mix gitlab.trigger [branch] [vars]      # Trigger new pipeline
      mix gitlab.monitor [pipeline_id]        # Monitor pipeline until completion
      mix gitlab.retry [pipeline_id]          # Retry failed pipeline
      mix gitlab.cancel [pipeline_id]         # Cancel running pipeline

  ### Deployment

      mix gitlab.deploy [environment]         # Deploy to environment (staging/production)

  ### Information

      mix gitlab.project                      # Show project information
      mix gitlab.jobs [pipeline_id]           # List pipeline jobs

  ## Configuration

  Set the following environment variables:

      export GITLAB_API_TOKEN="***REMOVED***"
      export GITLAB_PROJECT_ID="12345678"
      export GITLAB_API_URL="https://gitlab.com/api/v4"  # Optional

  Get your GitLab token from: https://gitlab.com/-/profile/personal_access_tokens
  Required scopes: api, read_api, read_repository

  ## Examples

      # Check latest pipeline status on main branch
      mix gitlab.status main

      # Trigger deployment pipeline
      mix gitlab.trigger develop

      # Monitor specific pipeline
      mix gitlab.monitor 12345

      # Deploy to staging
      mix gitlab.deploy staging
  """
  use Mix.Task

  alias Prismatic.Utils.GitLabClient

  @shortdoc "GitLab CI/CD operations"

  # Type specifications for better code quality
  @type command :: String.t()
  @type args :: [String.t()]
  @type pipeline_id :: pos_integer()
  @type branch :: String.t()
  @type environment :: String.t()
  @type config :: %{token: String.t(), project_id: String.t(), base_url: String.t()}

  @impl Mix.Task
  @spec run(args()) :: :ok | no_return()
  def run(args) do
    case args do
      [] ->
        show_help()

      [command | rest] ->
        execute_command(command, rest)
    end
  end

  @spec execute_command(command(), args()) :: :ok
  defp execute_command("status", args) do
    branch = Enum.at(args, 0, "main")
    show_pipeline_status(branch)
  end

  defp execute_command("trigger", args) do
    branch = Enum.at(args, 0, "develop")
    trigger_pipeline(branch)
  end

  defp execute_command("monitor", args) do
    case args do
      [pipeline_id_str | _] ->
        pipeline_id = String.to_integer(pipeline_id_str)
        monitor_pipeline(pipeline_id)

      [] ->
        Mix.shell().error("Error: Pipeline ID required")
        Mix.shell().info("Usage: mix gitlab.monitor <pipeline_id>")
    end
  end

  defp execute_command("retry", args) do
    case args do
      [pipeline_id_str | _] ->
        pipeline_id = String.to_integer(pipeline_id_str)
        retry_pipeline(pipeline_id)

      [] ->
        Mix.shell().error("Error: Pipeline ID required")
        Mix.shell().info("Usage: mix gitlab.retry <pipeline_id>")
    end
  end

  defp execute_command("cancel", args) do
    case args do
      [pipeline_id_str | _] ->
        pipeline_id = String.to_integer(pipeline_id_str)
        cancel_pipeline(pipeline_id)

      [] ->
        Mix.shell().error("Error: Pipeline ID required")
        Mix.shell().info("Usage: mix gitlab.cancel <pipeline_id>")
    end
  end

  defp execute_command("deploy", args) do
    environment = Enum.at(args, 0, "staging")
    deploy_to_environment(environment)
  end

  defp execute_command("project", _args) do
    show_project_info()
  end

  defp execute_command("jobs", args) do
    case args do
      [pipeline_id_str | _] ->
        pipeline_id = String.to_integer(pipeline_id_str)
        show_pipeline_jobs(pipeline_id)

      [] ->
        Mix.shell().error("Error: Pipeline ID required")
        Mix.shell().info("Usage: mix gitlab.jobs <pipeline_id>")
    end
  end

  defp execute_command(command, _args) do
    Mix.shell().error("Unknown command: #{command}")
    show_help()
  end

  # Command implementations

  @spec show_pipeline_status(branch()) :: :ok
  defp show_pipeline_status(branch) do
    with_config(fn config ->
      Mix.shell().info("Fetching latest pipeline for branch: #{branch}")

      case GitLabClient.get_latest_pipeline(config, branch) do
        {:ok, pipeline} ->
          Mix.shell().info("\n" <> format_pipeline(pipeline))

        {:error, :not_found} ->
          Mix.shell().error("No pipeline found for branch: #{branch}")

        {:error, reason} ->
          Mix.shell().error("Error: #{inspect(reason)}")
      end
    end)
  end

  @spec trigger_pipeline(branch()) :: :ok
  defp trigger_pipeline(branch) do
    with_config(fn config ->
      Mix.shell().info("Triggering pipeline on branch: #{branch}")

      case GitLabClient.trigger_pipeline(config, branch) do
        {:ok, pipeline} ->
          Mix.shell().info("Pipeline triggered successfully!")
          Mix.shell().info("\n" <> format_pipeline(pipeline))

        {:error, reason} ->
          Mix.shell().error("Failed to trigger pipeline: #{inspect(reason)}")
      end
    end)
  end

  @spec monitor_pipeline(pipeline_id()) :: :ok
  defp monitor_pipeline(pipeline_id) do
    with_config(fn config ->
      Mix.shell().info("Monitoring pipeline ##{pipeline_id}...")
      Mix.shell().info("(This may take a while. Press Ctrl+C to stop monitoring)")

      case GitLabClient.wait_for_pipeline(config, pipeline_id, poll_interval: 5_000) do
        {:ok, %{"status" => "success"} = pipeline} ->
          Mix.shell().info("\nPipeline completed successfully!")
          Mix.shell().info(format_pipeline(pipeline))

        {:ok, %{"status" => status} = pipeline} ->
          Mix.shell().error("\nPipeline completed with status: #{status}")
          Mix.shell().info(format_pipeline(pipeline))

        {:error, :timeout} ->
          Mix.shell().error("Pipeline monitoring timed out")

        {:error, reason} ->
          Mix.shell().error("Error: #{inspect(reason)}")
      end
    end)
  end

  @spec retry_pipeline(pipeline_id()) :: :ok
  defp retry_pipeline(pipeline_id) do
    with_config(fn config ->
      Mix.shell().info("Retrying pipeline ##{pipeline_id}...")

      case GitLabClient.retry_pipeline(config, pipeline_id) do
        {:ok, pipeline} ->
          Mix.shell().info("Pipeline retried successfully!")
          Mix.shell().info("\n" <> format_pipeline(pipeline))

        {:error, reason} ->
          Mix.shell().error("Failed to retry pipeline: #{inspect(reason)}")
      end
    end)
  end

  @spec cancel_pipeline(pipeline_id()) :: :ok
  defp cancel_pipeline(pipeline_id) do
    with_config(fn config ->
      Mix.shell().info("Canceling pipeline ##{pipeline_id}...")

      case GitLabClient.cancel_pipeline(config, pipeline_id) do
        {:ok, pipeline} ->
          Mix.shell().info("Pipeline canceled successfully!")
          Mix.shell().info("\n" <> format_pipeline(pipeline))

        {:error, reason} ->
          Mix.shell().error("Failed to cancel pipeline: #{inspect(reason)}")
      end
    end)
  end

  @spec deploy_to_environment(environment()) :: :ok
  defp deploy_to_environment(environment) do
    with_config(fn config ->
      branch =
        case environment do
          "staging" -> "develop"
          "production" -> "main"
          _ -> environment
        end

      Mix.shell().info("Deploying to #{environment} from branch: #{branch}")

      case GitLabClient.trigger_pipeline(config, branch, %{DEPLOY_ENV: environment}) do
        {:ok, %{"id" => pipeline_id}} ->
          Mix.shell().info("Deployment pipeline triggered: ##{pipeline_id}")
          Mix.shell().info("\nMonitoring deployment...")

          case GitLabClient.wait_for_pipeline(config, pipeline_id, poll_interval: 5_000) do
            {:ok, %{"status" => "success"} = pipeline} ->
              Mix.shell().info("\nDeployment completed successfully!")
              Mix.shell().info(format_pipeline(pipeline))

            {:ok, %{"status" => status} = pipeline} ->
              Mix.shell().error("\nDeployment completed with status: #{status}")
              Mix.shell().info(format_pipeline(pipeline))

            {:error, :timeout} ->
              Mix.shell().error("Deployment monitoring timed out")

            {:error, reason} ->
              Mix.shell().error("Deployment error: #{inspect(reason)}")
          end

        {:error, reason} ->
          Mix.shell().error("Failed to trigger deployment: #{inspect(reason)}")
      end
    end)
  end

  @spec show_project_info() :: :ok
  defp show_project_info do
    with_config(fn config ->
      Mix.shell().info("Fetching project information...")

      case GitLabClient.get_project_info(config) do
        {:ok, project} ->
          Mix.shell().info("\n" <> format_project(project))

        {:error, reason} ->
          Mix.shell().error("Error: #{inspect(reason)}")
      end
    end)
  end

  @spec show_pipeline_jobs(pipeline_id()) :: :ok
  defp show_pipeline_jobs(pipeline_id) do
    with_config(fn config ->
      Mix.shell().info("Fetching jobs for pipeline ##{pipeline_id}...")

      case GitLabClient.get_pipeline_jobs(config, pipeline_id) do
        {:ok, jobs} ->
          Mix.shell().info("\n#{format_jobs(jobs)}")

        {:error, reason} ->
          Mix.shell().error("Error: #{inspect(reason)}")
      end
    end)
  end

  # Formatters

  @spec format_pipeline(map()) :: String.t()
  defp format_pipeline(pipeline) do
    """
    Pipeline ##{pipeline["id"]}
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    Status:      #{format_status(pipeline["status"])}
    Branch:      #{pipeline["ref"]}
    Created:     #{pipeline["created_at"]}
    Updated:     #{pipeline["updated_at"]}
    Duration:    #{format_duration(pipeline["duration"])}
    URL:         #{pipeline["web_url"]}
    """
  end

  @spec format_project(map()) :: String.t()
  defp format_project(project) do
    """
    Project: #{project["name_with_namespace"]}
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    URL:              #{project["web_url"]}
    Default Branch:   #{project["default_branch"]}
    Visibility:       #{project["visibility"]}
    Created:          #{project["created_at"]}
    Last Activity:    #{project["last_activity_at"]}
    """
  end

  @spec format_jobs([map()]) :: String.t()
  defp format_jobs(jobs) do
    header = """
    Jobs (#{length(jobs)} total)
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    """

    job_list =
      Enum.map_join(jobs, "\n", fn job ->
        "  #{format_job_status(job["status"])} #{job["stage"]}/#{job["name"]} - #{job["web_url"]}"
      end)

    header <> "\n" <> job_list
  end

  @spec format_status(String.t() | nil) :: String.t()
  defp format_status(status) do
    case status do
      "success" -> "success (ok)"
      "failed" -> "failed (error)"
      "running" -> "running"
      "pending" -> "pending"
      "canceled" -> "canceled"
      "skipped" -> "skipped"
      nil -> "unknown"
      _ -> to_string(status)
    end
  end

  @spec format_job_status(String.t() | nil) :: String.t()
  defp format_job_status(status) do
    case status do
      "success" -> "[ok]"
      "failed" -> "[ERR]"
      "running" -> "[...]"
      "pending" -> "[wait]"
      "canceled" -> "[x]"
      "skipped" -> "[skip]"
      _ -> "[?]"
    end
  end

  @spec format_duration(nil | number()) :: String.t()
  defp format_duration(nil), do: "N/A"
  defp format_duration(seconds), do: "#{seconds}s"

  @spec show_help() :: :ok
  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  # Configuration

  @spec get_config() :: {:ok, config()} | {:error, String.t()}
  defp get_config do
    token = System.get_env("GITLAB_API_TOKEN") || System.get_env("GITLAB_TOKEN")
    project_id = System.get_env("GITLAB_PROJECT_ID")
    base_url = System.get_env("GITLAB_API_URL") || "https://gitlab.com/api/v4"

    cond do
      is_nil(token) or token == "" ->
        {:error, "GITLAB_API_TOKEN environment variable not set"}

      is_nil(project_id) or project_id == "" ->
        {:error, "GITLAB_PROJECT_ID environment variable not set"}

      true ->
        {:ok, %{token: token, project_id: project_id, base_url: base_url}}
    end
  end

  @spec with_config((config() -> any())) :: :ok
  defp with_config(fun) do
    case get_config() do
      {:ok, config} ->
        fun.(config)

      {:error, message} ->
        Mix.shell().error("Configuration error: #{message}")
        Mix.shell().info("")
        Mix.shell().info("Required environment variables:")
        Mix.shell().info("  GITLAB_API_TOKEN - Your GitLab personal access token")
        Mix.shell().info("  GITLAB_PROJECT_ID - Your project ID (e.g., 'username/project' or numeric ID)")
        Mix.shell().info("")
        Mix.shell().info("Get your token from: https://gitlab.com/-/profile/personal_access_tokens")
    end
  end
end
