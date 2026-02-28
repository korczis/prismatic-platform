defmodule Prismatic.AIAD.Loader do
  @moduledoc """
  AIAD Loader stub for loading pipeline and agent definitions.

  This module provides a stub implementation for loading AIAD pipeline definitions.
  The full implementation will load pipeline YAML/TOML definitions from the
  `.aiad/` directory structure.

  ## Usage

      {:ok, pipeline} = Loader.load_pipeline("issue-created.pipe")

  ## Pipeline Definition Format

  Pipelines are defined in `.aiad/pipelines/*.pipe.md` files with YAML frontmatter:

      ```yaml
      id: issue-created.pipe
      name: Issue Created Pipeline
      stages:
        - id: notify
          agents: ["notification-agent"]
        - id: classify
          agents: ["issue-classifier-agent"]
      ```
  """

  require Logger

  @type pipeline_id :: String.t()
  @type pipeline_def :: %{
          id: String.t(),
          name: String.t(),
          stages: [map()],
          metadata: map()
        }

  @doc """
  Loads a pipeline definition by ID.

  ## Parameters

  - `pipeline_id` - The pipeline identifier (e.g., "issue-created.pipe")

  ## Returns

  - `{:ok, pipeline_def}` - Pipeline definition loaded successfully
  - `{:error, :not_found}` - Pipeline not found
  - `{:error, reason}` - Loading failed

  ## Examples

      iex> Loader.load_pipeline("issue-created.pipe")
      {:ok, %{id: "issue-created.pipe", name: "Issue Created", stages: [...]}}
  """
  @spec load_pipeline(pipeline_id()) :: {:ok, pipeline_def()} | {:error, term()}
  def load_pipeline(pipeline_id) when is_binary(pipeline_id) do
    Logger.debug("[AIAD.Loader] Loading pipeline: #{pipeline_id}")

    # Stub implementation - returns default pipeline structure
    # Full implementation will load from .aiad/ directory
    if String.ends_with?(pipeline_id, ".pipe") do
      pipeline_name =
        pipeline_id
        |> String.replace(".pipe", "")
        |> String.replace("-", " ")
        |> String.split()
        |> Enum.map(&String.capitalize/1)
        |> Enum.join(" ")

      {:ok,
       %{
         id: pipeline_id,
         name: pipeline_name,
         stages: default_stages_for(pipeline_id),
         metadata: %{
           loaded_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
           source: :stub
         }
       }}
    else
      {:error, :not_found}
    end
  end

  def load_pipeline(_) do
    {:error, {:invalid_id, "Pipeline ID must be a string"}}
  end

  @doc """
  Loads an agent definition by ID.

  ## Parameters

  - `agent_id` - The agent identifier

  ## Returns

  - `{:ok, agent_def}` - Agent definition loaded successfully
  - `{:error, :not_found}` - Agent not found
  """
  @spec load_agent(String.t()) :: {:ok, map()} | {:error, term()}
  def load_agent(agent_id) when is_binary(agent_id) do
    Logger.debug("[AIAD.Loader] Loading agent: #{agent_id}")

    {:ok,
     %{
       id: agent_id,
       name: agent_id |> String.replace("-", " ") |> String.capitalize(),
       capabilities: [],
       metadata: %{source: :stub}
     }}
  end

  def load_agent(_), do: {:error, {:invalid_id, "Agent ID must be a string"}}

  # Private functions

  defp default_stages_for("issue-created.pipe") do
    [
      %{id: "classify", agents: ["issue-classifier"]},
      %{id: "notify", agents: ["notification-agent"]}
    ]
  end

  defp default_stages_for("issue-started.pipe") do
    [
      %{id: "setup", agents: ["environment-setup-agent"]},
      %{id: "notify", agents: ["notification-agent"]}
    ]
  end

  defp default_stages_for("issue-review.pipe") do
    [
      %{id: "validate", agents: ["code-review-agent"]},
      %{id: "notify", agents: ["notification-agent"]}
    ]
  end

  defp default_stages_for("issue-completed.pipe") do
    [
      %{id: "archive", agents: ["archival-agent"]},
      %{id: "metrics", agents: ["metrics-collector-agent"]},
      %{id: "notify", agents: ["notification-agent"]}
    ]
  end

  defp default_stages_for("issue-blocked.pipe") do
    [
      %{id: "analyze", agents: ["blocker-analyzer-agent"]},
      %{id: "escalate", agents: ["escalation-agent"]}
    ]
  end

  defp default_stages_for(_pipeline_id) do
    [%{id: "default", agents: []}]
  end
end
