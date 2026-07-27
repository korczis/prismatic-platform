defmodule Prismatic.Investigations.ProvenanceManifests do
  @moduledoc """
  Append-only context for signed report manifests
  (ADR-028 Provenance Spine, Workstream 5).

  - `create_for_report/1` — builds the ordered custody triple list from the
    report's structured `claims`, computes the report content hash, signs
    the canonical body with ED25519 (`Prismatic.Crypto.Signer`), and inserts
    an immutable `report_manifests` row. A report without claims cannot be
    manifested (`{:error, :no_claims}`); a signing failure is an error —
    there is NO silent hash fallback (ZERO pillar, unlike the legacy Catch
    pipeline).
  - `verify/1` — recomputes the canonical body encoding, checks the stored
    ED25519 signature against the stored public key, and cross-checks the
    body's embedded `report_content_hash`. The deep chain walk
    (claim → ir_result → artifact → recomputed SHA-256) is exercised by the
    custody-walk acceptance test, which uses this function as its final
    step.

  ## Append-Only Doctrine

  This context intentionally exposes NO update and NO delete functions.

  ## Canonical signing input

  The signature covers the canonical JSON encoding of the body (recursively
  key-sorted via `Prismatic.PromptLibrary.ContentHash.canonicalize/1`,
  after a JSON round-trip normalizing atom keys to strings). This makes
  verification stable across the PostgreSQL JSONB round-trip.
  """

  alias Prismatic.Crypto.Signer
  alias Prismatic.Investigations.EpistemicReport
  alias Prismatic.Investigations.ReportManifest
  alias Prismatic.PromptLibrary.ContentHash
  alias Prismatic.Repo

  @type create_error ::
          :no_claims
          | {:signing_failed, term()}
          | {:signing_key_unavailable, term()}
          | Ecto.Changeset.t()

  @doc """
  Creates an immutable signed manifest for the given report.

  The report must carry at least one structured claim (ADR-028 W3 shape:
  `"text"` plus `"ir_result_id"` and/or `"artifact_hash"`).
  """
  @spec create_for_report(EpistemicReport.t()) ::
          {:ok, ReportManifest.t()} | {:error, create_error()}
  def create_for_report(%EpistemicReport{} = report) do
    with {:ok, triples} <- custody_triples(report),
         report_hash = report_content_hash(report),
         body = build_body(report, triples, report_hash),
         {:ok, signature} <- sign_body(body) do
      %ReportManifest{}
      |> ReportManifest.changeset(%{
        report_id: report.id,
        case_id: report.case_id,
        version: 1,
        body: body,
        report_content_hash: report_hash,
        signature: Base.encode64(signature.signature),
        public_key: Base.encode64(signature.public_key),
        algorithm: to_string(signature.algorithm),
        signed_at: DateTime.utc_now()
      })
      |> Repo.insert()
    end
  end

  @doc """
  Verifies a manifest: ED25519 signature over the canonical body encoding
  plus internal consistency of the embedded report content hash.

  Returns `{:ok, :valid}` or `{:error, reason}` — never a boolean, never a
  silent pass.
  """
  @spec verify(ReportManifest.t()) :: {:ok, :valid} | {:error, term()}
  def verify(%ReportManifest{} = manifest) do
    with :ok <- check_embedded_hash(manifest),
         {:ok, signature_binary} <- decode64(manifest.signature, :signature),
         {:ok, public_key} <- decode64(manifest.public_key, :public_key) do
      manifest.body
      |> canonical_encoding()
      |> Signer.verify(signature_binary, public_key)
    end
  end

  @doc """
  Fetches a manifest by report id (most recent version first).
  """
  @spec get_by_report_id(Ecto.UUID.t()) :: ReportManifest.t() | nil
  def get_by_report_id(report_id) do
    import Ecto.Query

    ReportManifest
    |> where([m], m.report_id == ^report_id)
    |> order_by([m], desc: m.version, desc: m.inserted_at)
    |> limit(1)
    |> Repo.one()
  end

  ## Internals

  defp custody_triples(%EpistemicReport{claims: claims}) when is_list(claims) do
    triples =
      Enum.map(claims, fn claim ->
        %{
          "text" => Map.get(claim, "text") || Map.get(claim, :text),
          "ir_result_id" => Map.get(claim, "ir_result_id") || Map.get(claim, :ir_result_id),
          "artifact_hash" => Map.get(claim, "artifact_hash") || Map.get(claim, :artifact_hash)
        }
      end)

    if triples == [] do
      {:error, :no_claims}
    else
      {:ok, triples}
    end
  end

  defp custody_triples(_), do: {:error, :no_claims}

  defp report_content_hash(%EpistemicReport{} = report) do
    %{
      "summary" => report.summary,
      "sections" => report.sections,
      "claims" => report.claims
    }
    |> canonical_encoding()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp build_body(report, triples, report_hash) do
    %{
      "report_id" => report.id,
      "case_id" => report.case_id,
      "claims" => triples,
      "report_content_hash" => report_hash,
      "generated_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  # Canonical, JSONB-round-trip-stable encoding: normalize keys via a JSON
  # round-trip, then recursively key-sort before encoding.
  defp canonical_encoding(term) do
    term
    |> Jason.encode!()
    |> Jason.decode!()
    |> ContentHash.canonicalize()
    |> Jason.encode!()
  end

  defp sign_body(body) do
    with {:ok, private_key} <- signing_key() do
      case Signer.sign(canonical_encoding(body), private_key) do
        {:ok, signature} -> {:ok, signature}
        {:error, reason} -> {:error, {:signing_failed, reason}}
      end
    end
  end

  defp signing_key do
    case Application.get_env(:prismatic, :manifest_signing_key) do
      nil ->
        case Signer.generate_keypair() do
          {:ok, keypair} -> {:ok, keypair.private_key}
          {:error, reason} -> {:error, {:signing_key_unavailable, reason}}
        end

      {:system, env_var} ->
        case System.get_env(env_var) do
          nil -> {:error, {:signing_key_unavailable, {:env_missing, env_var}}}
          encoded -> decode64(encoded, :signing_key)
        end

      key when is_binary(key) ->
        {:ok, key}
    end
  end

  defp check_embedded_hash(%ReportManifest{} = manifest) do
    embedded = Map.get(manifest.body || %{}, "report_content_hash")

    if embedded == manifest.report_content_hash do
      :ok
    else
      {:error, :report_content_hash_mismatch}
    end
  end

  defp decode64(value, field) do
    case Base.decode64(value) do
      {:ok, decoded} -> {:ok, decoded}
      :error -> {:error, {:invalid_base64, field}}
    end
  end
end
