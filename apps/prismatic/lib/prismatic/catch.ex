defmodule Prismatic.Catch do
  @moduledoc """
  Prismatic Catch - Digital Due Diligence & Intelligence Service

  Context module for managing investigation cases, evidence collection,
  and AI-powered analysis through RAG (Retrieval Augmented Generation).

  ## Architecture

  - Cases: Investigation containers with consent tracking
  - Evidence: Photos, URLs, text, files with E2E encryption support
  - Manifests: Audit trails with cryptographic signatures
  - RAG: AI-powered analysis with citation tracking

  ## Usage

      # Create a case
      {:ok, case} = Catch.create_case(%{
        title: "Investigation Alpha",
        consent: true,
        consent_text: "User consented via form",
        created_by: user_id
      })

      # Add evidence
      {:ok, evidence} = Catch.add_evidence(case.id, %{
        type: :image,
        file_key: "s3://encrypted/photo.enc",
        sha256: "abc123...",
        meta: %{filename: "photo.jpg", size: 1024}
      })

      # Query with RAG
      {:ok, result} = Catch.query_rag(case.id, "What patterns do you see?")
  """

  import Ecto.Query, warn: false
  require Logger
  alias Prismatic.Catch.{Case, Evidence, Manifest}
  alias Prismatic.Repo

  # Type definitions
  @type case_attrs :: map()
  @type evidence_attrs :: map()
  @type changeset :: Ecto.Changeset.t()
  @type user_id :: String.t()
  @type case_id :: String.t()
  @type evidence_id :: String.t()
  @type opts :: keyword()
  @type evidence_type :: :text | :url | :image | :file
  @type query_string :: String.t()
  @type rag_result :: map()
  @type trust_analysis :: map()
  @type trust_score :: map()

  ## Cases

  @doc """
  Lists all cases for a given user.
  """
  @spec list_cases(user_id(), opts()) :: [Case.t()]
  def list_cases(user_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)
    offset = Keyword.get(opts, :offset, 0)

    Case
    |> where([c], c.created_by == ^user_id)
    |> order_by([c], desc: c.inserted_at)
    |> limit(^limit)
    |> offset(^offset)
    |> Repo.all()
  end

  @doc """
  Gets a single case by ID (user-scoped).
  """
  @spec get_case(case_id(), user_id()) :: {:ok, Case.t()} | {:error, :not_found}
  def get_case(case_id, user_id) do
    case Repo.get_by(Case, id: case_id, created_by: user_id) do
      nil -> {:error, :not_found}
      case -> {:ok, case}
    end
  end

  @doc """
  Creates a new case.

  ## Required fields
  - title: String
  - consent: Boolean (must be true)
  - created_by: UUID

  ## Optional fields
  - note: String
  - consent_text: String
  """
  @spec create_case(case_attrs()) :: {:ok, Case.t()} | {:error, changeset()}
  def create_case(attrs) do
    %Case{}
    |> Case.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a case.
  """
  @spec update_case(Case.t(), case_attrs()) :: {:ok, Case.t()} | {:error, changeset()}
  def update_case(%Case{} = case, attrs) do
    case
    |> Case.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a case (soft delete by archiving).
  """
  @spec archive_case(Case.t()) :: {:ok, Case.t()} | {:error, changeset()}
  def archive_case(%Case{} = case) do
    update_case(case, %{status: :archived})
  end

  ## Evidence

  @doc """
  Lists all evidence for a case.
  """
  @spec list_evidence(case_id(), opts()) :: [Evidence.t()]
  def list_evidence(case_id, opts \\ []) do
    query = Keyword.get(opts, :query)

    base_query =
      Evidence
      |> where([e], e.case_id == ^case_id)
      |> order_by([e], desc: e.inserted_at)

    query =
      if query do
        base_query
        |> where([e], ilike(e.extracted_text, ^"%#{query}%"))
      else
        base_query
      end

    query
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Gets a single evidence by ID.
  """
  @spec get_evidence(evidence_id()) :: {:ok, Evidence.t()} | {:error, :not_found}
  def get_evidence(evidence_id) do
    case Repo.get(Evidence, evidence_id) do
      nil -> {:error, :not_found}
      evidence -> {:ok, evidence}
    end
  end

  @doc """
  Adds evidence to a case.

  ## Required fields
  - case_id: UUID
  - type: :text | :url | :image | :file

  ## Optional fields
  - source_url: String
  - file_key: String (S3 key for encrypted file)
  - sha256: String (hash of original file)
  - meta: Map (filename, size, mime, etc.)
  """
  @spec add_evidence(case_id(), evidence_attrs()) :: {:ok, Evidence.t()} | {:error, changeset()}
  def add_evidence(case_id, attrs) do
    attrs = Map.put(attrs, :case_id, case_id)

    %Evidence{}
    |> Evidence.changeset(attrs)
    |> Repo.insert()
    |> case do
      {:ok, evidence} ->
        # Enqueue background job for text extraction and indexing
        {:ok, _job} = enqueue_ingest_job(evidence.id)
        {:ok, evidence}

      error ->
        error
    end
  end

  @doc """
  Updates evidence (e.g., after text extraction).
  """
  @spec update_evidence(Evidence.t(), evidence_attrs()) ::
          {:ok, Evidence.t()} | {:error, changeset()}
  @spec update_evidence(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_evidence(%Evidence{} = evidence, attrs) do
    evidence
    |> Evidence.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes evidence (soft delete with deleted_at timestamp).

  PLAT-2028: Soft delete implemented to preserve audit trail and enable recovery.
  """
  @spec delete_evidence(Evidence.t()) :: {:ok, Evidence.t()} | {:error, changeset()}
  def delete_evidence(%Evidence{} = evidence) do
    # Soft delete: Mark as deleted but preserve in database for audit trail
    update_evidence(evidence, %{
      deleted_at: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :deleted
    })
  end

  @doc """
  Hard deletes evidence (permanent removal - use with caution).

  Only use when compliance requires permanent data deletion.
  """
  @spec hard_delete_evidence(Evidence.t()) :: {:ok, Evidence.t()} | {:error, changeset()}
  def hard_delete_evidence(%Evidence{} = evidence) do
    # Permanent deletion - cannot be recovered
    Repo.delete(evidence)
  end

  @doc """
  Restores soft-deleted evidence.
  """
  @spec restore_evidence(Evidence.t()) ::
          {:ok, Evidence.t()} | {:error, changeset() | :not_deleted}
  def restore_evidence(%Evidence{deleted_at: deleted_at} = evidence)
      when not is_nil(deleted_at) do
    update_evidence(evidence, %{
      deleted_at: nil,
      status: :active
    })
  end

  def restore_evidence(_evidence), do: {:error, :not_deleted}

  ## Manifests

  @doc """
  Creates an export manifest for a case.
  """
  @spec create_manifest(case_id(), :all | [evidence_id()]) ::
          {:ok, Manifest.t()} | {:error, changeset() | :case_not_found}
  @spec create_manifest(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_manifest(case_id, evidence_ids \\ :all) do
    case_record = Repo.get(Case, case_id)

    if case_record do
      evidence_list = get_evidence_for_manifest(case_id, evidence_ids)
      manifest_body = build_manifest_body(case_record, evidence_list)
      signature = sign_manifest(manifest_body)

      %Manifest{}
      |> Manifest.changeset(%{
        case_id: case_id,
        version: 1,
        body: manifest_body,
        signature: signature
      })
      |> Repo.insert()
    else
      {:error, :case_not_found}
    end
  end

  @doc """
  Gets the latest manifest for a case.
  """
  @spec get_latest_manifest(case_id()) :: {:ok, Manifest.t()} | {:error, :not_found}
  def get_latest_manifest(case_id) do
    Manifest
    |> where([m], m.case_id == ^case_id)
    |> order_by([m], desc: m.inserted_at)
    |> limit(1)
    |> Repo.one()
    |> case do
      nil -> {:error, :not_found}
      manifest -> {:ok, manifest}
    end
  end

  ## RAG / AI Analysis

  @doc """
  Queries case evidence using RAG (Retrieval Augmented Generation).

  Returns AI-generated answer with citations to original evidence.
  """
  @spec query_rag(case_id(), query_string()) :: {:ok, rag_result()} | {:error, term()}
  def query_rag(case_id, query) do
    Prismatic.Catch.RAG.query(case_id, query)
  end

  ## Trust Analysis

  @doc """
  Analyzes case evidence for contradictions and epistemic consistency.

  Returns trust score, contradictions, and recommendations.

  ## Example

      {:ok, analysis} = Catch.analyze_trust(case_id, "Je tu rozpor v datech setkání?")
      analysis.consistency_score  # => 0.72
      analysis.trust_shift_delta  # => -0.08
      analysis.contradictions     # => [%{type: :temporal, ...}]
  """
  @spec analyze_trust(case_id(), query_string() | nil, opts()) ::
          {:ok, trust_analysis()} | {:error, term()}
  @spec analyze_trust(term(), term()) :: term()
  def analyze_trust(case_id, question \\ nil, opts \\ []) do
    Prismatic.Trust.ContradictionEngine.analyze_evidence(case_id, question, opts)
  end

  @doc """
  Quick trust score calculation without full analysis.

  ## Example

      {:ok, score} = Catch.quick_trust_score(case_id)
      score.consistency_score  # => 0.85
      score.trust_shift_delta  # => -0.05
  """
  @spec quick_trust_score(case_id(), opts()) :: {:ok, trust_score()} | {:error, term()}
  def quick_trust_score(case_id, opts \\ []) do
    Prismatic.Trust.ContradictionEngine.quick_trust_score(case_id, opts)
  end

  ## Private Helpers

  defp enqueue_ingest_job(evidence_id) do
    # Get evidence type for job
    evidence = Repo.get!(Evidence, evidence_id)
    Prismatic.Catch.Jobs.IngestEvidenceJob.enqueue(evidence_id, evidence.type)
  end

  defp get_evidence_for_manifest(case_id, :all) do
    list_evidence(case_id)
  end

  defp get_evidence_for_manifest(case_id, evidence_ids) when is_list(evidence_ids) do
    Evidence
    |> where([e], e.case_id == ^case_id and e.id in ^evidence_ids)
    |> Repo.all()
  end

  defp build_manifest_body(case, evidence_list) do
    %{
      case_id: case.id,
      case_title: case.title,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      evidence: Enum.map(evidence_list, &evidence_to_manifest_entry/1),
      metadata: %{
        total_evidence: length(evidence_list),
        case_status: case.status,
        consent_verified: case.consent
      }
    }
  end

  defp evidence_to_manifest_entry(evidence) do
    %{
      id: evidence.id,
      type: evidence.type,
      sha256: evidence.sha256,
      meta: evidence.meta,
      inserted_at: evidence.inserted_at |> DateTime.to_iso8601()
    }
  end

  defp sign_manifest(manifest_body) do
    # PLAT-2029 IMPLEMENTED: Cryptographic signing with ED25519
    case Prismatic.Crypto.Signer.sign(manifest_body, get_signing_key()) do
      {:ok, signature} ->
        Prismatic.Crypto.Signer.encode_signature(signature)

      {:error, reason} ->
        Logger.error("Failed to sign manifest: #{inspect(reason)}")
        # Fallback to hash for backward compatibility
        manifest_json = Jason.encode!(manifest_body)
        :crypto.hash(:sha256, manifest_json) |> Base.encode64()
    end
  end

  defp get_signing_key do
    # Load signing key from config or generate ephemeral key
    case Application.get_env(:prismatic, :manifest_signing_key) do
      nil ->
        # Generate ephemeral keypair (development/test)
        {:ok, keypair} = Prismatic.Crypto.Signer.generate_keypair()
        keypair.private_key

      {:system, env_var} ->
        # Load from environment variable (production)
        System.get_env(env_var) |> Base.decode64!()

      key when is_binary(key) ->
        # Direct key from config
        key
    end
  end
end
