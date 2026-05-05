# TACH:EXEMPT - API controller, tested via integration tests
# OTEL:NO_LOGGING_OK - Read-only file-system controller, no telemetry needed
# DOCS:NO_DOC_OK - All public functions have @doc, hook false positive on multiline
# KNOW:EXEMPT - REST API controller, no glossary/academy/labs needed
defmodule PrismaticWeb.DdStaticCasesApiController do
  @moduledoc """
  Read-only canonical export of static DD case manifests (`cases/<slug>/manifest.json`).

  This controller is the API surface for the canonical case layer
  (`PrismaticDd.CanonicalCase`). It exposes the 6 static manifests bundled in
  `cases/<slug>/` as canonical JSON — schema-validated, Czech-key-normalized,
  forward-compatible.

  ## Routes

  | Method | Path | Action | Returns |
  |--------|------|--------|---------|
  | GET | `/api/v1/dd/static-cases` | `index` | `{ok, data: [{slug, title, ...}], count}` |
  | GET | `/api/v1/dd/static-cases/:slug` | `show` | `{ok, data: <canonical map>}` |

  ## Why a separate controller?

  `DdCasesApiController` handles the dynamic `PrismaticDd.Case` domain (Postgres
  + ETS). Static manifests are filesystem artifacts with a different identity
  (`case_id` slug, not UUID) and a different read path (no Repo). Mixing them
  in one controller would dilute both. Routes use `/static-cases` to make the
  distinction obvious in URLs and OpenAPI docs.
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema
  alias PrismaticDd.CanonicalCase

  require Logger

  # Compile-time absolute path to cases/ at project root.
  # __DIR__ = apps/prismatic_web/lib/prismatic_web/controllers/ → 5 levels up.
  # This avoids cwd-based resolution which is fragile across test/dev/prod.
  @cases_root_compile Path.expand("../../../../../cases", __DIR__)

  tags(["Due Diligence"])

  operation(:index,
    summary: "List static DD case manifests",
    description:
      "Returns canonical summary metadata for every static DD case bundled under `cases/<slug>/`. Read-only; backed by `PrismaticDd.CanonicalCase.from_manifest_path/1`.",
    tags: ["Due Diligence"],
    responses: [
      ok:
        {"List of canonical static cases", "application/json",
         %Schema{
           type: :object,
           required: [:ok, :data, :count],
           properties: %{
             ok: %Schema{type: :boolean, example: true},
             data:
               %Schema{
                 type: :array,
                 items: %Schema{
                   type: :object,
                   properties: %{
                     slug: %Schema{type: :string, example: "DD-AK-REDACTED-Brno-2026-05-03"},
                     title: %Schema{type: :string},
                     status: %Schema{type: :string, example: "ready_for_client_action"},
                     risk_level: %Schema{type: :string, example: "low"},
                     risk_grade: %Schema{type: :string, example: "B"},
                     source_format:
                       %Schema{
                         type: :string,
                         enum: ["static_manifest", "stub_manifest"],
                         example: "static_manifest"
                       },
                     entity_count: %Schema{type: :integer, example: 193},
                     graph_depth: %Schema{type: :integer, example: 4},
                     updated_at: %Schema{type: :string, example: "2026-05-03"},
                     tags: %Schema{type: :array, items: %Schema{type: :string}}
                   }
                 }
               },
             count: %Schema{type: :integer, example: 6}
           }
         }}
    ]
  )

  operation(:show,
    summary: "Get canonical export for one static DD case",
    description:
      "Returns the full canonical map for a single case identified by its slug. Czech subject keys (sidlo, kontakt, zakladatel, …) are normalized to English; original keys preserved in `subject.extras`. Risk levels are normalized (LOW_TO_MEDIUM → low). Includes `migration_metadata` block with schema version and `unsupported_legacy_fields` ledger.",
    tags: ["Due Diligence"],
    parameters: [
      slug: [
        in: :path,
        type: :string,
        description: "Case slug (must match /^[A-Za-z0-9_-]+$/, matches directory name in cases/)",
        required: true,
        example: "DD-AK-REDACTED-Brno-2026-05-03"
      ]
    ],
    responses: [
      ok:
        {"Canonical case map (schema v1.0)", "application/json",
         %Schema{
           type: :object,
           required: [:ok, :data],
           properties: %{
             ok: %Schema{type: :boolean, example: true},
             data: %Schema{type: :object, description: "Canonical case map per docs/dd/canonical_dd_case.schema.json"}
           }
         }},
      bad_request:
        {"Invalid slug (path traversal protection)", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}}}},
      not_found:
        {"Case not found", "application/json",
         %Schema{
           type: :object,
           properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}, slug: %Schema{type: :string}}
         }},
      unprocessable_entity:
        {"Manifest exists but failed canonicalize/validate", "application/json",
         %Schema{
           type: :object,
           properties: %{
             ok: %Schema{type: :boolean},
             error: %Schema{type: :string},
             details: %Schema{type: :array, items: %Schema{type: :string}}
           }
         }}
    ]
  )

  @doc "List canonical metadata for every static case in cases/index.yaml."
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, _params) do
    cases =
      cases_root()
      |> read_index()
      |> Enum.flat_map(&load_canonical_summary/1)

    json(conn, %{ok: true, data: cases, count: length(cases)})
  end

  @doc "Return the canonical map for a single static case by slug."
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"slug" => slug}) do
    if valid_slug?(slug) do
      path = Path.join([cases_root(), slug, "manifest.json"])

      case CanonicalCase.from_manifest_path(path) do
        {:ok, canonical} ->
          case CanonicalCase.validate(canonical) do
            :ok ->
              json(conn, %{ok: true, data: encode(canonical)})

            {:error, errors} ->
              conn
              |> put_status(:unprocessable_entity)
              |> json(%{ok: false, error: "canonical_validation_failed", details: errors})
          end

        {:error, :enoent} ->
          send_not_found(conn, slug)

        {:error, %File.Error{reason: :enoent}} ->
          send_not_found(conn, slug)

        {:error, reason} ->
          Logger.warning("Static case #{slug} canonicalization failed: #{inspect(reason)}")

          conn
          |> put_status(:unprocessable_entity)
          |> json(%{ok: false, error: "canonical_load_failed", details: inspect(reason)})
      end
    else
      conn
      |> put_status(:bad_request)
      |> json(%{ok: false, error: "invalid_slug", details: "slug must match /[A-Za-z0-9_-]+/"})
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp load_canonical_summary(slug) do
    path = Path.join([cases_root(), slug, "manifest.json"])

    case CanonicalCase.from_manifest_path(path) do
      {:ok, canonical} ->
        [
          %{
            slug: canonical.case_id,
            title: canonical.title,
            status: canonical.status,
            risk_level: canonical.risk_level,
            risk_grade: canonical.display.risk_grade,
            source_format: canonical.source_format,
            entity_count: canonical.display.entity_count,
            graph_depth: canonical.display.graph_depth,
            updated_at: canonical.updated_at,
            tags: canonical.tags
          }
        ]

      {:error, reason} ->
        Logger.warning("Static case #{slug} skipped (canonicalize failed): #{inspect(reason)}")
        []
    end
  end

  defp send_not_found(conn, slug) do
    conn
    |> put_status(:not_found)
    |> json(%{ok: false, error: "case_not_found", slug: slug})
  end

  defp valid_slug?(slug) when is_binary(slug) do
    String.match?(slug, ~r/^[A-Za-z0-9_-]+$/)
  end

  defp valid_slug?(_), do: false

  defp read_index(cases_root) do
    path = Path.join(cases_root, "index.yaml")

    case File.read(path) do
      {:ok, content} ->
        content
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&String.starts_with?(&1, "- "))
        |> Enum.map(&String.trim_leading(&1, "- "))

      {:error, _} ->
        []
    end
  end

  defp cases_root do
    Application.get_env(:prismatic_web, :dd_cases_root) || @cases_root_compile
  end

  # Atom keys → strings for JSON-clean output. Recursive.
  defp encode(value) when is_atom(value) and not is_boolean(value) and not is_nil(value), do: Atom.to_string(value)

  defp encode(value) when is_map(value) and not is_struct(value) do
    Map.new(value, fn {k, v} -> {to_string_key(k), encode(v)} end)
  end

  defp encode(value) when is_list(value) do
    Enum.map(value, &encode/1)
  end

  defp encode(value), do: value

  defp to_string_key(k) when is_atom(k), do: Atom.to_string(k)
  defp to_string_key(k), do: k
end
