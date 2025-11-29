defmodule PrismaticCrawlerCore.ArtifactSerializer do
  @moduledoc """
  Serialize crawler artifacts to IRResult format for Step 2 integration.

  Transforms crawler-specific artifact format to standardized IRResult
  for consumption by RunCoordinator and agent ecosystem.

  ## Example

      artifact = %{
        type: :osint_finding,
        data: %{email: "test@example.com", breaches: []},
        source_url: "https://haveibeenpwned.com/api/...",
        confidence: 1.0,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      ir_result = ArtifactSerializer.to_ir_result(
        artifact,
        "run-123",
        "email-intelligence-specialist"
      )
  """

  alias PrismaticCrawlerCore.CrawlerBehaviour

  @doc """
  Convert crawler artifact to IRResult.

  ## Parameters

  - `artifact` - Crawler artifact (see `CrawlerBehaviour.artifact()`)
  - `run_id` - Investigation run identifier
  - `agent_id` - Agent identifier that produced the artifact

  ## Returns

  Map in IRResult format ready for persistence.
  """
  @spec to_ir_result(CrawlerBehaviour.artifact(), String.t(), String.t()) :: map()
  def to_ir_result(artifact, run_id, agent_id) do
    %{
      run_id: run_id,
      agent_id: agent_id,
      result_type: map_artifact_type(artifact.type),
      osint_data: artifact.data,
      confidence_score: artifact.confidence,
      metadata: %{
        source_url: artifact.source_url,
        crawled_at: artifact.timestamp,
        artifact_type: artifact.type
      },
      timestamp: artifact.timestamp
    }
  end

  @doc """
  Convert multiple crawler artifacts to IRResults.

  ## Parameters

  - `artifacts` - List of crawler artifacts
  - `run_id` - Investigation run identifier
  - `agent_id` - Agent identifier that produced the artifacts

  ## Returns

  List of IRResult maps ready for persistence.
  """
  @spec to_ir_results([CrawlerBehaviour.artifact()], String.t(), String.t()) :: [map()]
  def to_ir_results(artifacts, run_id, agent_id) when is_list(artifacts) do
    Enum.map(artifacts, &to_ir_result(&1, run_id, agent_id))
  end

  @doc """
  Validate artifact structure.

  ## Parameters

  - `artifact` - Artifact to validate

  ## Returns

  - `:ok` - Artifact is valid
  - `{:error, reason}` - Artifact is invalid
  """
  @spec validate_artifact(map()) :: :ok | {:error, term()}
  def validate_artifact(artifact) do
    required_keys = [:type, :data, :source_url, :confidence, :timestamp]

    cond do
      not is_map(artifact) ->
        {:error, :not_a_map}

      not Enum.all?(required_keys, &Map.has_key?(artifact, &1)) ->
        {:error, :missing_required_keys}

      artifact.confidence < 0.0 or artifact.confidence > 1.0 ->
        {:error, :invalid_confidence_score}

      not is_map(artifact.data) ->
        {:error, :invalid_data_format}

      true ->
        :ok
    end
  end

  # Private Helpers

  defp map_artifact_type(:html_content), do: :osint_data
  defp map_artifact_type(:json_data), do: :osint_data
  defp map_artifact_type(:xml_data), do: :osint_data
  defp map_artifact_type(:social_profile), do: :osint_data
  defp map_artifact_type(:business_record), do: :osint_data
  defp map_artifact_type(:legal_document), do: :osint_data
  defp map_artifact_type(:osint_finding), do: :evidence
  defp map_artifact_type(:metadata), do: :metadata
  defp map_artifact_type(:link), do: :metadata
  defp map_artifact_type(_), do: :osint_data
end
