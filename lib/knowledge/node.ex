defmodule Knowledge.Node do
  @moduledoc """
  Canonical knowledge graph node — the normalized intermediate representation
  that every extractor produces and every renderer consumes.

  Renderers (Obsidian, JSON graph) MUST NOT re-analyze source files. Extraction
  happens once; this struct is the contract between extraction and rendering.

  ## Stable identity

  `id` is deterministic and namespaced, e.g.:

    * `doc:docs/architecture/agents.md`
    * `adr:0017`
    * `policy:zero-error-runtime-operations`
    * `app:prismatic_web`
    * `module:Foo.Bar` (Phase 2 — Elixir extractor)

  Never derive `id` from content hashes or random UUIDs — it must survive
  re-runs and (where detectable) file renames.
  """

  @enforce_keys [:id, :kind, :title, :source]
  defstruct [
    :id,
    :kind,
    :title,
    :source,
    documentation: nil,
    frontmatter: %{},
    headings: [],
    metadata: %{},
    aliases: [],
    tags: [],
    topics: [],
    components: [],
    status: :unknown,
    document_type: :unknown,
    generated: false,
    outgoing_links: [],
    content_hash: nil,
    note_path: nil
  ]

  # outgoing_links is a list of {:md, target} | {:wiki, target} tuples,
  # tagged by actual source syntax (see Knowledge.Extractor.Markdown) so
  # the resolver never has to re-guess link type from the target's shape.

  @type kind ::
          :project
          | :application
          | :module
          | :protocol
          | :behaviour
          | :callback
          | :function
          | :macro
          | :type
          | :component
          | :concept
          | :architecture
          | :adr
          | :policy
          | :specification
          | :guide
          | :research
          | :report
          | :roadmap
          | :prompt
          | :document
          | :moc
          | :archive_index
          | :external_system
          | :unknown

  @type document_type ::
          :overview
          | :architecture
          | :adr
          | :policy
          | :specification
          | :roadmap
          | :plan
          | :research
          | :report
          | :guide
          | :reference
          | :prompt
          | :investigation
          | :meeting_note
          | :concept
          | :component_documentation
          | :historical
          | :generated
          | :unknown

  @type source :: %{
          required(:path) => String.t(),
          optional(:line) => non_neg_integer() | nil,
          optional(:git_commit) => String.t() | nil,
          optional(:last_modified) => String.t() | nil
        }

  @type t :: %__MODULE__{
          id: String.t(),
          kind: kind(),
          title: String.t(),
          source: source(),
          documentation: String.t() | nil,
          frontmatter: map(),
          headings: [String.t()],
          metadata: map(),
          aliases: [String.t()],
          tags: [String.t()],
          topics: [String.t()],
          components: [String.t()],
          status: :active | :superseded | :deprecated | :proposed | :accepted | :unknown,
          document_type: document_type(),
          generated: boolean(),
          outgoing_links: [{:md, String.t()} | {:wiki, String.t()}],
          content_hash: String.t() | nil,
          note_path: String.t() | nil
        }

  @doc "Build a stable node id for a source-backed document."
  @spec doc_id(String.t()) :: String.t()
  def doc_id(relative_path) when is_binary(relative_path), do: "doc:" <> relative_path

  @doc "Build a stable node id for an ADR by its number."
  @spec adr_id(String.t() | integer()) :: String.t()
  def adr_id(number) when is_integer(number) do
    "adr:" <> (number |> Integer.to_string() |> String.pad_leading(4, "0"))
  end

  def adr_id(number) when is_binary(number), do: "adr:" <> number

  @doc "Build a stable node id for a policy by its slug."
  @spec policy_id(String.t()) :: String.t()
  def policy_id(slug) when is_binary(slug), do: "policy:" <> slug

  @doc "Build a stable node id for an umbrella application."
  @spec app_id(String.t()) :: String.t()
  def app_id(name) when is_binary(name), do: "app:" <> name

  @doc "Build a stable node id for a synthesized canonical concept note."
  @spec concept_id(String.t()) :: String.t()
  def concept_id(slug) when is_binary(slug), do: "concept:" <> slug
end
