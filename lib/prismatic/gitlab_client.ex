defmodule Prismatic.GitLabClient do
  @moduledoc """
  GitLab API client for deployment automation, pipeline monitoring, and CI/CD integration.

  This module provides a comprehensive interface to GitLab's API for:
  - Pipeline management and monitoring
  - Deployment automation
  - Job status tracking
  - Merge request operations
  - Repository management

  ## Configuration

  Set the following environment variables:
  - `GITLAB_API_TOKEN` - GitLab personal access token or project token
  - `GITLAB_PROJECT_ID` - GitLab project ID (e.g., "12345678")
  - `GITLAB_API_URL` - GitLab API URL (default: "https://gitlab.com/api/v4")

  ## Usage

      # Get pipeline status
      {:ok, status} = GitLabClient.get_pipeline_status(pipeline_id)

      # Trigger a new pipeline
      {:ok, pipeline} = GitLabClient.trigger_pipeline("main", %{})

      # Monitor pipeline until completion
      {:ok, final_status} = GitLabClient.wait_for_pipeline(pipeline_id)
  """

  require Logger

  @base_url System.get_env("GITLAB_API_URL", "https://gitlab.com/api/v4")
  @project_id System.get_env("GITLAB_PROJECT_ID")
  @api_token System.get_env("GITLAB_API_TOKEN")

  @doc """
  Gets the status of a specific pipeline.

  ## Parameters
  - `pipeline_id` - The ID of the pipeline

  ## Returns
  - `{:ok, pipeline}` - Pipeline data with status
  - `{:error, reason}` - Error details
  """
  @spec get_pipeline_status(integer()) :: {:ok, map()} | {:error, term()}
  def get_pipeline_status(pipeline_id) do
    url = "#{@base_url}/projects/#{@project_id}/pipelines/#{pipeline_id}"

    case http_get(url) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, Jason.decode!(body)}

      {:ok, %{status: status, body: body}} ->
        {:error, "HTTP #{status}: #{body}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Triggers a new pipeline on a specific branch or tag.

  ## Parameters
  - `ref` - Branch name or tag
  - `variables` - Map of pipeline variables (optional)

  ## Returns
  - `{:ok, pipeline}` - Created pipeline data
  - `{:error, reason}` - Error details
  """
  @spec trigger_pipeline(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def trigger_pipeline(ref, variables \\ %{}) do
    url = "#{@base_url}/projects/#{@project_id}/pipeline"

    vars =
      Enum.map(variables, fn {key, value} ->
        %{"key" => to_string(key), "value" => to_string(value)}
      end)

    body = Jason.encode!(%{"ref" => ref, "variables" => vars})

    case http_post(url, body) do
      {:ok, %{status: 201, body: response_body}} ->
        {:ok, Jason.decode!(response_body)}

      {:ok, %{status: status, body: response_body}} ->
        {:error, "HTTP #{status}: #{response_body}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Waits for a pipeline to complete (success or failure).

  Uses responsive polling with `receive/after` pattern for graceful cancellation
  and zero blocking on hot paths. Supports early termination via message passing.

  ## Parameters
  - `pipeline_id` - The ID of the pipeline
  - `opts` - Options
    - `:timeout` - Maximum wait time in milliseconds (default: 3600000 = 1 hour)
    - `:poll_interval` - Poll interval in milliseconds (default: 10000 = 10 seconds)

  ## Returns
  - `{:ok, pipeline}` - Final pipeline state
  - `{:error, :timeout}` - Pipeline didn't complete within timeout
  - `{:error, :cancelled}` - Pipeline monitoring cancelled via message
  - `{:error, reason}` - Other errors

  ## Message-Based Cancellation
  Send `{:cancel_pipeline_wait, pipeline_id}` to the calling process to stop monitoring.
  """
  @spec wait_for_pipeline(integer(), keyword()) :: {:ok, map()} | {:error, term()}
  def wait_for_pipeline(pipeline_id, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 3_600_000)
    poll_interval = Keyword.get(opts, :poll_interval, 10_000)
    start_time = System.monotonic_time(:millisecond)

    wait_loop(pipeline_id, start_time, timeout, poll_interval)
  end

  defp wait_loop(pipeline_id, start_time, timeout, poll_interval) do
    case get_pipeline_status(pipeline_id) do
      {:ok, %{"status" => status} = pipeline} when status in ["success", "failed", "canceled", "skipped"] ->
        Logger.info("Pipeline #{pipeline_id} completed with status: #{status}")
        {:ok, pipeline}

      {:ok, %{"status" => status}} ->
        elapsed = System.monotonic_time(:millisecond) - start_time

        if elapsed >= timeout do
          Logger.error("Pipeline #{pipeline_id} timed out after #{elapsed}ms")
          {:error, :timeout}
        else
          Logger.debug("Pipeline #{pipeline_id} status: #{status}, waiting...")

          # Responsive polling pattern - supports graceful cancellation
          receive do
            {:cancel_pipeline_wait, ^pipeline_id} ->
              Logger.info("Pipeline #{pipeline_id} monitoring cancelled")
              {:error, :cancelled}
          after
            poll_interval ->
              wait_loop(pipeline_id, start_time, timeout, poll_interval)
          end
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Gets all jobs for a specific pipeline.

  ## Parameters
  - `pipeline_id` - The ID of the pipeline

  ## Returns
  - `{:ok, jobs}` - List of jobs
  - `{:error, reason}` - Error details
  """
  @spec get_pipeline_jobs(integer()) :: {:ok, list(map())} | {:error, term()}
  def get_pipeline_jobs(pipeline_id) do
    url = "#{@base_url}/projects/#{@project_id}/pipelines/#{pipeline_id}/jobs"

    case http_get(url) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, Jason.decode!(body)}

      {:ok, %{status: status, body: body}} ->
        {:error, "HTTP #{status}: #{body}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Gets the latest pipeline for a specific branch.

  ## Parameters
  - `ref` - Branch name or tag

  ## Returns
  - `{:ok, pipeline}` - Latest pipeline data
  - `{:error, reason}` - Error details
  """
  @spec get_latest_pipeline(String.t()) :: {:ok, map()} | {:error, term()}
  def get_latest_pipeline(ref) do
    url = "#{@base_url}/projects/#{@project_id}/pipelines?ref=#{URI.encode(ref)}&per_page=1"

    case http_get(url) do
      {:ok, %{status: 200, body: body}} ->
        case Jason.decode!(body) do
          [pipeline | _] -> {:ok, pipeline}
          [] -> {:error, :not_found}
        end

      {:ok, %{status: status, body: body}} ->
        {:error, "HTTP #{status}: #{body}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Retries all failed jobs in a pipeline.

  ## Parameters
  - `pipeline_id` - The ID of the pipeline

  ## Returns
  - `{:ok, pipeline}` - Updated pipeline data
  - `{:error, reason}` - Error details
  """
  @spec retry_pipeline(integer()) :: {:ok, map()} | {:error, term()}
  def retry_pipeline(pipeline_id) do
    url = "#{@base_url}/projects/#{@project_id}/pipelines/#{pipeline_id}/retry"

    case http_post(url, "") do
      {:ok, %{status: 201, body: body}} ->
        {:ok, Jason.decode!(body)}

      {:ok, %{status: status, body: body}} ->
        {:error, "HTTP #{status}: #{body}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Cancels a running pipeline.

  ## Parameters
  - `pipeline_id` - The ID of the pipeline

  ## Returns
  - `{:ok, pipeline}` - Updated pipeline data
  - `{:error, reason}` - Error details
  """
  @spec cancel_pipeline(integer()) :: {:ok, map()} | {:error, term()}
  def cancel_pipeline(pipeline_id) do
    url = "#{@base_url}/projects/#{@project_id}/pipelines/#{pipeline_id}/cancel"

    case http_post(url, "") do
      {:ok, %{status: 200, body: body}} ->
        {:ok, Jason.decode!(body)}

      {:ok, %{status: status, body: body}} ->
        {:error, "HTTP #{status}: #{body}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Creates a new merge request.

  ## Parameters
  - `source_branch` - Source branch name
  - `target_branch` - Target branch name (default: "main")
  - `title` - MR title
  - `description` - MR description (optional)

  ## Returns
  - `{:ok, merge_request}` - Created MR data
  - `{:error, reason}` - Error details
  """
  @spec create_merge_request(String.t(), String.t(), String.t(), String.t()) ::
          {:ok, map()} | {:error, term()}
  def create_merge_request(source_branch, target_branch \\ "main", title, description \\ "") do
    url = "#{@base_url}/projects/#{@project_id}/merge_requests"

    body =
      Jason.encode!(%{
        "source_branch" => source_branch,
        "target_branch" => target_branch,
        "title" => title,
        "description" => description
      })

    case http_post(url, body) do
      {:ok, %{status: 201, body: response_body}} ->
        {:ok, Jason.decode!(response_body)}

      {:ok, %{status: status, body: response_body}} ->
        {:error, "HTTP #{status}: #{response_body}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Gets project information.

  ## Returns
  - `{:ok, project}` - Project data
  - `{:error, reason}` - Error details
  """
  @spec get_project_info() :: {:ok, map()} | {:error, term()}
  def get_project_info do
    url = "#{@base_url}/projects/#{@project_id}"

    case http_get(url) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, Jason.decode!(body)}

      {:ok, %{status: status, body: body}} ->
        {:error, "HTTP #{status}: #{body}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private HTTP helpers

  defp http_get(url) do
    headers = build_headers()

    case HTTPoison.get(url, headers) do
      {:ok, response} ->
        {:ok, response}

      {:error, %HTTPoison.Error{reason: reason}} ->
        {:error, reason}
    end
  end

  defp http_post(url, body) do
    headers = build_headers()

    case HTTPoison.post(url, body, headers) do
      {:ok, response} ->
        {:ok, response}

      {:error, %HTTPoison.Error{reason: reason}} ->
        {:error, reason}
    end
  end

  defp build_headers do
    [
      {"PRIVATE-TOKEN", @api_token || ""},
      {"Content-Type", "application/json"}
    ]
  end

  @doc """
  Validates the GitLab configuration.

  ## Returns
  - `:ok` - Configuration is valid
  - `{:error, reason}` - Configuration is invalid
  """
  @spec validate_config() :: :ok | {:error, String.t()}
  def validate_config do
    cond do
      is_nil(@api_token) or @api_token == "" ->
        {:error, "GITLAB_API_TOKEN environment variable is not set"}

      is_nil(@project_id) or @project_id == "" ->
        {:error, "GITLAB_PROJECT_ID environment variable is not set"}

      true ->
        :ok
    end
  end
end
