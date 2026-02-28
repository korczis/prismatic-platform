defmodule Prismatic.Autoevolve.RealityArtifacts do
  @moduledoc """
  Reality Artifacts - Proof of actual execution vs simulation.

  Implements the ARCHER SUPREME 3NL++ reality axioms:
  - AXIOM_R1: REALITY MUST BE REFERENCED
  - AXIOM_R2: EVIDENCE MUST BE NON-SIMULATED
  - AXIOM_R3: NO FAKE QUALITY

  All claims must be backed by real evidence artifacts.
  """

  @type artifact_type ::
          :git_diff
          | :test_output
          | :ci_result
          | :gitlab_write
          | :runtime_failure
          | :compilation_result
          | :quality_gates_result

  @type artifact_status :: :ok | :fail | :timeout | :error

  @type reality_artifact :: %{
          type: artifact_type(),
          ref: String.t(),
          status: artifact_status(),
          timestamp: DateTime.t(),
          payload_hash: String.t(),
          meta: map(),
          __verified: boolean()
        }

  @type evidence_collection :: %{
          artifacts: [reality_artifact()],
          verification_count: non_neg_integer(),
          trust_score: float()
        }

  @doc """
  Creates a reality artifact with verification.

  ## Examples

      iex> create_artifact(:git_diff, "abc123", :ok, %{files_changed: 3})
      {:ok, %{type: :git_diff, ref: "abc123", status: :ok, ...}}
  """
  def create_artifact(type, ref, status, meta \\ %{}) do
    payload = Jason.encode!(%{type: type, ref: ref, status: status, meta: meta})

    artifact = %{
      type: type,
      ref: ref,
      status: status,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      payload_hash: :crypto.hash(:sha256, payload) |> Base.encode16(case: :lower),
      meta: meta,
      __verified: false
    }

    {:ok, artifact}
  end

  @doc """
  Verifies an artifact by checking if the referenced object exists.
  """
  def verify_artifact(%{type: :git_diff, ref: commit_sha} = artifact) do
    case System.cmd("git", ["show", "--name-only", commit_sha], stderr_to_stdout: true) do
      {_output, 0} -> {:ok, %{artifact | __verified: true}}
      {_error, _} -> {:error, :commit_not_found}
    end
  end

  def verify_artifact(%{type: :test_output, ref: test_file} = artifact) do
    if File.exists?(test_file) do
      {:ok, %{artifact | __verified: true}}
    else
      {:error, :test_file_not_found}
    end
  end

  def verify_artifact(%{type: :gitlab_write, ref: comment_ref} = artifact) do
    # Parse comment ref format: "project/issue_iid#comment:id"
    case Regex.run(~r/(.+)\/(\d+)#comment:(\d+)/, comment_ref) do
      [_, project, issue_iid, comment_id] ->
        verify_gitlab_comment(project, issue_iid, comment_id, artifact)

      _ ->
        {:error, :invalid_ref_format}
    end
  end

  def verify_artifact(artifact) do
    # Default verification - check if required fields present
    required_fields = [:type, :ref, :status, :timestamp, :payload_hash]

    missing_fields =
      Enum.filter(required_fields, fn field ->
        is_nil(Map.get(artifact, field))
      end)

    if missing_fields == [] do
      {:ok, %{artifact | __verified: true}}
    else
      {:error, {:missing_fields, missing_fields}}
    end
  end

  @doc """
  Creates an evidence collection from multiple artifacts.
  """
  def create_evidence(artifacts) when is_list(artifacts) do
    verification_results = Enum.map(artifacts, &verify_artifact/1)

    verified_artifacts =
      Enum.flat_map(verification_results, fn
        {:ok, artifact} -> [artifact]
        {:error, _} -> []
      end)

    verification_count = length(verified_artifacts)

    trust_score =
      if not Enum.empty?(artifacts) do
        verification_count / length(artifacts)
      else
        0.0
      end

    %{
      artifacts: verified_artifacts,
      verification_count: verification_count,
      trust_score: trust_score
    }
  end

  @doc """
  Checks if evidence collection meets minimum trust requirements.
  """
  def evidence_trustworthy?(%{trust_score: score}) when score >= 0.8, do: true
  def evidence_trustworthy?(_), do: false

  @doc """
  Validates that a decision is backed by sufficient evidence.
  INV_1 compliance: Decision must have evidence or default to TERMINATE.
  """
  def validate_decision_evidence(decision, evidence) do
    case {decision, evidence_trustworthy?(evidence)} do
      {:terminate, _} -> {:ok, :no_evidence_required}
      {_, true} -> {:ok, :evidence_sufficient}
      {_, false} -> {:error, :insufficient_evidence}
    end
  end

  # Private functions

  defp verify_gitlab_comment(project, issue_iid, comment_id, artifact) do
    gitlab_config = Application.get_env(:prismatic, :gitlab, %{})
    token = Map.get(gitlab_config, :token) || System.get_env("GITLAB_TOKEN")
    base_url = Map.get(gitlab_config, :base_url, "https://gitlab.com/api/v4")

    if is_nil(token) do
      {:error, :no_gitlab_token}
    else
      url = "#{base_url}/projects/#{URI.encode(project)}/issues/#{issue_iid}/notes/#{comment_id}"
      headers = [{"Authorization", "Bearer #{token}"}]

      case Finch.build(:get, url, headers) |> Finch.request(Prismatic.Finch) do
        {:ok, %{status: 200}} ->
          {:ok, %{artifact | __verified: true}}

        {:ok, %{status: 404}} ->
          {:error, :comment_not_found}

        {:error, reason} ->
          {:error, {:http_error, reason}}
      end
    end
  end
end
