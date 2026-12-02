defmodule PrismaticDd.CanonicalCase do
  @moduledoc """
  Canonical Due-Diligence case representation — single union schema bridging
  the dynamic `PrismaticDd.Case` struct and static `<slug>/manifest.json` files in the
  local, untracked `cases/` tree (never committed; tests use `test/fixtures/cases`).

  ## Why

  The platform historically had **two parallel DD case worlds**:

  - **Dynamic**: `PrismaticDd.Case` struct (UI/API, ETS + JSON + Postgres `dd_cases`)
  - **Static**: `cases/<slug>/manifest.json` (consolidated by commit `95a1fdaa2d`)

  Each world had its own schema, validation rules, and renderer surface. Static
  manifests never went through any domain validation; dynamic structs never picked
  up the rich M&A / legal / OSINT metadata that lives in the manifests. There was
  no canonical contract.

  ## What this module is

  A pure normalization layer. It does **not** modify either source:

  - `from_struct/1` — `%PrismaticDd.Case{}` → canonical map
  - `from_manifest/2` — `(parsed_json_map, slug)` → canonical map
  - `from_manifest_path/1` — reads `manifest.json`, calls `from_manifest/2`
  - `validate/1` — verifies required keys, returns `:ok | {:error, [reason]}`
  - `schema_version/0` — `"1.0"`

  ## Design decisions

  1. **Union, not intersection.** Every distinguishing field from any source ends
     up in the canonical map. Missing fields are explicitly `nil`.
  2. **Forward-compatible.** Existing `PrismaticDd.Case` struct unchanged; metadata
     map carries canonical-extra keys (e.g. `subject`, `verdict`).
  3. **Czech-key normalization.** Subject keys like `sidlo`, `kontakt`, `zakladatel`
     are mapped to English equivalents. Originals are preserved in
     `subject.extras` so the source manifest stays the source of truth.
  4. **Risk normalization.** `LOW_TO_MEDIUM` → `:low` (lower bound wins). Letter
     grades (`A`-`E`) are preserved separately in `display.risk_grade`.
  5. **Stub auto-detection.** `status ∈ {research_only, stub, demo}` flips
     `source_format` from `:static_manifest` to `:stub_manifest`.
  6. **No data loss.** Unsupported legacy keys are preserved in `extras` and
     listed in `migration_metadata.unsupported_legacy_fields`.

  ## Usage

      iex> {:ok, canonical} = PrismaticDd.CanonicalCase.from_manifest_path(
      ...>   "apps/prismatic_dd/test/fixtures/cases/DD-EXAMPLE-Advokatni-Brno-2026-01-15/manifest.json")
      iex> canonical.case_id
      "DD-EXAMPLE-Advokatni-Brno-2026-01-15"
      iex> :ok = PrismaticDd.CanonicalCase.validate(canonical)
  """

  alias PrismaticDd.Case, as: DdCase

  @schema_version "1.0"

  @czech_subject_keys %{
    "sidlo" => :address,
    "kontakt" => :contact,
    "zakladatel" => :founder,
    "datum_vzniku" => :established_date,
    "datova_schranka" => :data_box_id,
    "pobocka" => :branch_office,
    "spis_zn" => :court_file
  }

  @stub_statuses ~w(research_only stub demo)

  @required_keys [
    :schema_version,
    :source_format,
    :case_id,
    :title,
    :subject,
    :context,
    :status,
    :display,
    :key_findings,
    :deliverables,
    :migration_metadata
  ]

  @doc "Schema version string. Bump when canonical shape changes."
  @spec schema_version() :: String.t()
  def schema_version, do: @schema_version

  @doc """
  Convert a `PrismaticDd.Case` struct to canonical form.

  The dynamic struct only has the slim 11-field shape, so most canonical fields
  default to nil/empty. `metadata` map is preserved in `extras`.
  """
  @spec from_struct(DdCase.t()) :: map()
  def from_struct(%DdCase{} = case_struct) do
    %{
      schema_version: @schema_version,
      source_format: :dynamic_struct,
      case_id: case_struct.id,
      title: case_struct.name,
      subject: %{
        name: case_struct.name,
        type: nil,
        ico: nil,
        dic: nil,
        address: nil,
        branch_office: nil,
        established_date: nil,
        data_box_id: nil,
        court_file: nil,
        contact: nil,
        founder: nil,
        extras: %{}
      },
      context: case_struct.description || "",
      doctrine: "AIAD-DD",
      language: "cs-CZ",
      created_at: format_datetime(case_struct.created_at),
      updated_at: format_datetime(case_struct.updated_at),
      version: nil,
      verdict: nil,
      risk_level: case_struct.risk_level,
      risk_score: nil,
      status: case_struct.status,
      display: %{
        headline: case_struct.name,
        tagline: case_struct.description || "",
        risk_grade: nil,
        color: nil,
        entity_count: length(case_struct.entity_ids),
        graph_depth: nil,
        verification_status: nil,
        dashboard_path: nil
      },
      key_findings: %{positive: [], yellow_flags: [], red_flags_blocking: []},
      deliverables: %{},
      tags: case_struct.tags,
      steps: [],
      candidates_disambiguation: [],
      key_corrections: [],
      graph: nil,
      tools_count: nil,
      extras: %{
        notes: case_struct.notes,
        entity_ids: case_struct.entity_ids,
        metadata: case_struct.metadata
      },
      migration_metadata: %{
        canonicalized_at: now_iso8601(),
        schema_version: @schema_version,
        unsupported_legacy_fields: [],
        source: :dynamic_struct
      }
    }
  end

  @doc """
  Convert a parsed manifest JSON map into canonical form.

  The slug must match the directory name. If the manifest contains `case_id`,
  it must equal the slug.
  """
  @spec from_manifest(map(), String.t()) :: {:ok, map()} | {:error, term()}
  def from_manifest(manifest, slug) when is_map(manifest) and is_binary(slug) do
    case validate_manifest_consistency(manifest, slug) do
      :ok ->
        canonical = build_from_manifest(manifest, slug)
        {:ok, canonical}

      {:error, _} = err ->
        err
    end
  end

  @doc "Read manifest.json from disk and canonicalize."
  @spec from_manifest_path(Path.t()) :: {:ok, map()} | {:error, term()}
  def from_manifest_path(path) when is_binary(path) do
    with {:ok, content} <- File.read(path),
         {:ok, manifest} <- Jason.decode(content) do
      slug = path |> Path.dirname() |> Path.basename()
      from_manifest(manifest, slug)
    end
  end

  @doc """
  Validate a canonical case map. Returns `:ok` or `{:error, reasons}`.
  """
  @spec validate(map()) :: :ok | {:error, [String.t()]}
  def validate(canonical) when is_map(canonical) do
    errors =
      []
      |> validate_required_keys(canonical)
      |> validate_schema_version(canonical)
      |> validate_subject(canonical)
      |> validate_status(canonical)
      |> validate_display(canonical)
      |> validate_key_findings(canonical)

    case errors do
      [] -> :ok
      _ -> {:error, Enum.reverse(errors)}
    end
  end

  def validate(_), do: {:error, ["not_a_map"]}

  # ---------------------------------------------------------------------------
  # Internal — manifest → canonical
  # ---------------------------------------------------------------------------

  defp validate_manifest_consistency(manifest, slug) do
    case Map.get(manifest, "case_id") do
      nil -> :ok
      ^slug -> :ok
      other -> {:error, "case_id mismatch: manifest says #{inspect(other)}, slug is #{slug}"}
    end
  end

  defp build_from_manifest(manifest, slug) do
    status = normalize_status(Map.get(manifest, "status"))

    source_format =
      cond do
        Map.get(manifest, "status") in @stub_statuses -> :stub_manifest
        stub_findings?(manifest) -> :stub_manifest
        true -> :static_manifest
      end

    {subject, subject_unsupported} = normalize_subject(Map.get(manifest, "subject", %{}))

    consumed = canonical_consumed_keys()
    extras = Map.drop(manifest, consumed)
    unsupported = subject_unsupported ++ Map.keys(extras)

    %{
      schema_version: @schema_version,
      source_format: source_format,
      case_id: Map.get(manifest, "case_id", slug),
      title: Map.get(manifest, "title", slug),
      subject: subject,
      context: Map.get(manifest, "context", ""),
      doctrine: Map.get(manifest, "doctrine", "AIAD-DD"),
      language: Map.get(manifest, "language", "cs-CZ"),
      created_at: Map.get(manifest, "created_at"),
      updated_at: Map.get(manifest, "updated_at"),
      version: Map.get(manifest, "version"),
      verdict: Map.get(manifest, "verdict"),
      risk_level: normalize_risk_level(Map.get(manifest, "risk_level")),
      risk_score: Map.get(manifest, "risk_score"),
      status: status,
      display: normalize_display(Map.get(manifest, "display", %{})),
      key_findings: normalize_key_findings(Map.get(manifest, "key_findings", %{})),
      deliverables: Map.get(manifest, "deliverables", %{}),
      tags: Map.get(manifest, "tags", []),
      steps: Map.get(manifest, "steps", []),
      candidates_disambiguation: Map.get(manifest, "candidates_disambiguation", []),
      key_corrections: merge_key_corrections(manifest),
      graph: normalize_graph(Map.get(manifest, "graph")),
      tools_count: Map.get(manifest, "tools_count"),
      extras: extras,
      migration_metadata: %{
        canonicalized_at: now_iso8601(),
        schema_version: @schema_version,
        unsupported_legacy_fields: Enum.uniq(unsupported),
        source: source_format
      }
    }
  end

  # Keys that the canonical map consumes; everything else lands in `extras`.
  defp canonical_consumed_keys do
    ~w(
      case_id title subject context doctrine language
      created_at updated_at version verdict risk_level risk_score
      status display key_findings deliverables tags steps
      candidates_disambiguation graph tools_count
      key_corrections key_corrections_v2 key_corrections_v3 ***REMOVED***
    )
  end

  # ---------------------------------------------------------------------------
  # Subject normalization (Czech key remap + extras preservation)
  # ---------------------------------------------------------------------------

  defp normalize_subject(subject) when is_map(subject) do
    canonical_keys = ~w(name type ico dic)
    czech_consumed = Map.keys(@czech_subject_keys)
    consumed = canonical_keys ++ czech_consumed

    base = %{
      name: Map.get(subject, "name") || "",
      type: Map.get(subject, "type") |> safe_atomize_subject_type(),
      ico: Map.get(subject, "ico"),
      dic: Map.get(subject, "dic"),
      address: nil,
      branch_office: nil,
      established_date: nil,
      data_box_id: nil,
      court_file: nil,
      contact: nil,
      founder: nil,
      extras: %{}
    }

    canonical_subject =
      Enum.reduce(@czech_subject_keys, base, fn {czech, english}, acc ->
        case Map.get(subject, czech) do
          nil -> acc
          value -> Map.put(acc, english, value)
        end
      end)

    extras_map = Map.drop(subject, consumed)
    canonical_subject = %{canonical_subject | extras: extras_map}

    {canonical_subject, Map.keys(extras_map)}
  end

  defp normalize_subject(_), do: {empty_subject(), []}

  defp empty_subject do
    %{
      name: "",
      type: nil,
      ico: nil,
      dic: nil,
      address: nil,
      branch_office: nil,
      established_date: nil,
      data_box_id: nil,
      court_file: nil,
      contact: nil,
      founder: nil,
      extras: %{}
    }
  end

  defp safe_atomize_subject_type(nil), do: nil

  defp safe_atomize_subject_type(s) when is_binary(s) do
    case s do
      "person" -> :person
      "organization" -> :organization
      "cluster" -> :cluster
      "ma_target" -> :ma_target
      "company" -> :organization
      other -> other
    end
  end

  defp safe_atomize_subject_type(other), do: other

  # ---------------------------------------------------------------------------
  # Status / risk / display / findings
  # ---------------------------------------------------------------------------

  defp normalize_status(nil), do: :active
  defp normalize_status(s) when is_atom(s), do: s

  defp normalize_status(s) when is_binary(s) do
    case s do
      "research_only" -> :research_only
      "ready_for_client_action" -> :ready_for_client_action
      "active" -> :active
      "draft" -> :draft
      "review" -> :review
      "closed" -> :closed
      "archived" -> :archived
      "stub" -> :stub
      "demo" -> :demo
      other -> other
    end
  end

  defp normalize_risk_level(nil), do: :unknown

  defp normalize_risk_level(level) when is_atom(level), do: level

  defp normalize_risk_level(level) when is_binary(level) do
    case String.upcase(level) do
      "LOW_TO_MEDIUM" -> :low
      "MEDIUM_TO_HIGH" -> :medium
      "LOW" -> :low
      "MEDIUM" -> :medium
      "HIGH" -> :high
      "CRITICAL" -> :critical
      "UNKNOWN" -> :unknown
      other -> String.downcase(other) |> safe_to_atom()
    end
  end

  defp safe_to_atom(s) when is_binary(s) do
    String.to_existing_atom(s)
  rescue
    ArgumentError -> s
  end

  defp normalize_display(d) when is_map(d) do
    %{
      headline: Map.get(d, "headline", ""),
      tagline: Map.get(d, "tagline", ""),
      risk_grade: Map.get(d, "risk_grade"),
      color: Map.get(d, "color"),
      entity_count: Map.get(d, "entity_count", 0),
      graph_depth: Map.get(d, "graph_depth", 0),
      verification_status: Map.get(d, "verification_status"),
      dashboard_path: Map.get(d, "dashboard_path", "index.html")
    }
  end

  defp normalize_display(_), do: normalize_display(%{})

  defp normalize_key_findings(kf) when is_map(kf) do
    %{
      positive: Map.get(kf, "positive", []),
      yellow_flags: Map.get(kf, "yellow_flags", []),
      red_flags_blocking: Map.get(kf, "red_flags_blocking", [])
    }
  end

  defp normalize_key_findings(_), do: %{positive: [], yellow_flags: [], red_flags_blocking: []}

  defp stub_findings?(manifest) do
    kf = Map.get(manifest, "key_findings", %{})
    pos = Map.get(kf, "positive", [])
    yel = Map.get(kf, "yellow_flags", [])
    red = Map.get(kf, "red_flags_blocking", [])
    pos == [] and yel == [] and red == []
  end

  defp merge_key_corrections(manifest) do
    base = Map.get(manifest, "key_corrections", [])
    v2 = Map.get(manifest, "key_corrections_v2", [])
    v3 = Map.get(manifest, "key_corrections_v3", [])
    v4 = Map.get(manifest, "***REMOVED***", [])
    Enum.uniq(base ++ v2 ++ v3 ++ v4)
  end

  defp normalize_graph(nil), do: nil

  defp normalize_graph(%{"nodes" => n, "edges" => e}) do
    %{nodes: n, edges: e}
  end

  defp normalize_graph(other), do: other

  # ---------------------------------------------------------------------------
  # Validation helpers
  # ---------------------------------------------------------------------------

  defp validate_required_keys(errors, canonical) do
    missing = @required_keys -- Map.keys(canonical)

    case missing do
      [] -> errors
      _ -> ["missing required keys: #{inspect(missing)}" | errors]
    end
  end

  defp validate_schema_version(errors, %{schema_version: @schema_version}), do: errors

  defp validate_schema_version(errors, %{schema_version: v}) do
    ["unsupported schema_version: #{inspect(v)} (expected #{@schema_version})" | errors]
  end

  defp validate_schema_version(errors, _), do: errors

  defp validate_subject(errors, %{subject: %{name: name}}) when is_binary(name) and name != "" do
    errors
  end

  defp validate_subject(errors, _), do: ["subject.name must be non-empty string" | errors]

  defp validate_status(errors, %{status: status}) when is_atom(status), do: errors
  defp validate_status(errors, _), do: ["status must be an atom" | errors]

  defp validate_display(errors, %{display: %{dashboard_path: p}}) when is_binary(p), do: errors
  defp validate_display(errors, _), do: ["display.dashboard_path must be string" | errors]

  defp validate_key_findings(errors, %{key_findings: %{positive: p, yellow_flags: y, red_flags_blocking: r}})
       when is_list(p) and is_list(y) and is_list(r), do: errors

  defp validate_key_findings(errors, _) do
    ["key_findings must have positive/yellow_flags/red_flags_blocking arrays" | errors]
  end

  # ---------------------------------------------------------------------------
  # Time helpers
  # ---------------------------------------------------------------------------

  defp format_datetime(nil), do: nil

  defp format_datetime(%DateTime{} = dt) do
    DateTime.to_iso8601(dt)
  end

  defp format_datetime(other) when is_binary(other), do: other

  defp now_iso8601 do
    DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
  end
end
