defmodule Prismatic.PromptLibrary.Context do
  @moduledoc """
  Ecto-backed implementation of the canonical Prompt Library subsystem (Phase 7).

  This module is the concrete implementation behind the thin public facade
  `Prismatic.PromptLibrary`. Callers OUTSIDE the Prompt Library domain (mix
  tasks, LiveViews, other contexts) should go through the facade, not here; this
  module exists so the public surface stays small and stable while the
  implementation is free to evolve (standard Phoenix context convention).

  Every public function returns either `{:ok, term}` or
  `{:error, %Prismatic.PromptLibrary.Error{}}` — never a bare `Ecto.Changeset`,
  never a raw string, and never raises for a recoverable condition. Ecto
  changeset errors are mapped into a typed `Error` whose `details` carry a plain
  `changeset_errors` map (via `Ecto.Changeset.traverse_errors/2`) so the raw
  `%Ecto.Changeset{}` struct never leaks to a caller.

  ## Reference resolution

  A `prompt_ref` is either a UUID-shaped `id` string OR a `slug`. Resolution
  tries a UUID lookup first, then falls back to a slug lookup (optionally scoped
  by `opts[:tenant_id]`). A `version_ref` is either a UUID-shaped version `id`,
  an exact `version` string, or one of the special refs `"default"` /
  `"latest"`. `"latest"` is resolved **chronologically** (highest `inserted_at`
  among published versions), never by lexicographic string comparison of the
  version label.

  ## Documented gaps (deferred to a later phase)

  * **deprecate/3 reason + replacement**: `Prismatic.PromptLibrary.Definition`
    has no columns for a deprecation `reason` or a `replacement_ref` pointer
    (Phase 1 schema). Rather than silently dropping them or reaching outside this
    module's file scope to add a migration/column, `deprecate/4` accepts and
    validates the params, performs the `active -> deprecated` status transition,
    and returns `{:ok, definition}`. Persisting `reason`/`replacement_ref`
    requires a dedicated schema column added in a later phase.
  * **execute/3, evaluate/3**: execution (Phase 4), caching (Phase 5) and
    evaluation (Phase 8) subsystems are being built in parallel and their
    integration is a later, non-parallel step. These entry points are STUBBED to
    return a `:not_found` error with the message
    `"not yet wired - Phase 4/5/8 integration pending"`. They deliberately do NOT
    alias/call the not-yet-existing modules.
  * **search/3**: this phase implements the "database lookup as source of truth"
    tier of the mission's search strategy — a plain SQL `ILIKE` scan over
    `name`/`description`/`slug`. The eventual Meilisearch projection is a
    separate, later concern and is NOT wired here.
  """

  import Ecto.Query

  alias Prismatic.PromptLibrary.Definition
  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.Renderer
  alias Prismatic.PromptLibrary.VariableValidator
  alias Prismatic.PromptLibrary.Version
  alias Prismatic.Repo

  @default_limit 50
  @max_limit 200

  # --- lifecycle: create ---

  @doc "See `Prismatic.PromptLibrary.create_definition/2`."
  @spec create_definition(map(), map()) :: {:ok, Definition.t()} | {:error, Error.t()}
  def create_definition(attrs, actor_context \\ %{}) do
    attrs = apply_actor(attrs, actor_context)

    %Definition{}
    |> Definition.changeset(attrs)
    |> Repo.insert()
    |> handle_write()
  end

  @doc "See `Prismatic.PromptLibrary.create_version/3`."
  @spec create_version(term(), map(), map()) :: {:ok, Version.t()} | {:error, Error.t()}
  def create_version(prompt_ref, attrs, _actor_context \\ %{}) do
    with {:ok, definition} <- resolve_definition(prompt_ref, []) do
      attrs = put_ref(attrs, :prompt_definition_id, definition.id)

      %Version{}
      |> Version.changeset(attrs)
      |> Repo.insert()
      |> handle_write()
    end
  end

  # --- lifecycle: publish ---

  @doc "See `Prismatic.PromptLibrary.publish/3`."
  @spec publish(term(), term(), map()) :: {:ok, Version.t()} | {:error, Error.t()}
  def publish(prompt_ref, version_ref, actor_context \\ %{}) do
    with {:ok, definition} <- resolve_definition(prompt_ref, []),
         {:ok, version} <- resolve_version(definition, version_ref, allow_draft: true) do
      publish_transaction(definition, version, actor_context)
    end
  end

  defp publish_transaction(definition, version, actor_context) do
    published_by = Map.get(actor_context, :published_by) || Map.get(actor_context, :owner_id)
    changeset = Version.publish_changeset(version, %{published_by: published_by})

    if changeset.valid? do
      run_publish(definition, changeset)
    else
      {:error, changeset_error(changeset)}
    end
  end

  defp run_publish(definition, changeset) do
    result =
      Repo.transaction(fn ->
        published = Repo.update!(changeset)

        # First publish auto-sets the default pointer; subsequent publishes do
        # NOT (changing the default afterwards requires an explicit
        # rollback_default/3 call — "rollback changes the default pointer, does
        # not rewrite history", applied symmetrically to first-publish-only).
        if is_nil(definition.default_version_id) do
          definition
          |> Ecto.Changeset.change(default_version_id: published.id)
          |> Repo.update!()
        end

        published
      end)

    case result do
      {:ok, published} ->
        {:ok, published}

      {:error, reason} ->
        {:error,
         Error.new(:conflict, "publish transaction failed", details: %{reason: inspect(reason)})}
    end
  end

  # --- lifecycle: deprecate / archive ---

  @doc "See `Prismatic.PromptLibrary.deprecate/4`."
  @spec deprecate(term(), String.t() | nil, term(), map()) ::
          {:ok, Definition.t()} | {:error, Error.t()}
  def deprecate(prompt_ref, _reason, _replacement_ref \\ nil, _actor_context \\ %{}) do
    # NOTE (documented gap): `reason` and `replacement_ref` are intentionally
    # unused here — the Definition schema has no column for them yet (see
    # @moduledoc). They are accepted to keep the stable API contract; persisting
    # them needs a schema column in a later phase.
    transition_status(prompt_ref, "deprecated")
  end

  @doc "See `Prismatic.PromptLibrary.archive/2`."
  @spec archive(term(), map()) :: {:ok, Definition.t()} | {:error, Error.t()}
  def archive(prompt_ref, _actor_context \\ %{}) do
    transition_status(prompt_ref, "archived")
  end

  defp transition_status(prompt_ref, target_status) do
    with {:ok, definition} <- resolve_definition(prompt_ref, []) do
      definition
      |> Definition.status_transition_changeset(%{status: target_status})
      |> Repo.update()
      |> handle_write()
    end
  end

  # --- reads ---

  @doc "See `Prismatic.PromptLibrary.get/2`."
  @spec get(term(), keyword()) :: {:ok, Definition.t()} | {:error, Error.t()}
  def get(prompt_ref, opts \\ []) do
    resolve_definition(prompt_ref, opts)
  end

  @doc "See `Prismatic.PromptLibrary.get_version/3`."
  @spec get_version(term(), term(), keyword()) :: {:ok, Version.t()} | {:error, Error.t()}
  def get_version(prompt_ref, version_ref, opts \\ []) do
    with {:ok, definition} <- resolve_definition(prompt_ref, []) do
      resolve_version(definition, version_ref, opts)
    end
  end

  @doc "See `Prismatic.PromptLibrary.list/2`."
  @spec list(map(), map()) :: {:ok, %{items: [Definition.t()], total: non_neg_integer()}}
  def list(filters \\ %{}, pagination \\ %{}) do
    base = apply_filters(from(d in Definition), filters)
    paginated_result(base, pagination)
  end

  @doc "See `Prismatic.PromptLibrary.search/3`."
  @spec search(String.t(), map(), map()) ::
          {:ok, %{items: [Definition.t()], total: non_neg_integer()}}
  def search(query, filters \\ %{}, pagination \\ %{}) do
    base =
      from(d in Definition)
      |> apply_filters(filters)
      |> apply_search(query)

    paginated_result(base, pagination)
  end

  defp paginated_result(base, pagination) do
    {limit, offset} = paginate(pagination)
    total = Repo.aggregate(base, :count, :id)

    items =
      base
      |> order_by([d], asc: d.slug)
      |> limit(^limit)
      |> offset(^offset)
      |> Repo.all()

    {:ok, %{items: items, total: total}}
  end

  # --- validate / render (thin delegation to the Phase 2 modules) ---

  @doc "See `Prismatic.PromptLibrary.validate/3`."
  @spec validate(term(), map(), keyword()) :: {:ok, map()} | {:error, Error.t()}
  def validate(prompt_or_version, variables, opts \\ [])

  def validate(%Version{} = version, variables, opts) do
    VariableValidator.validate(version.variable_schema || %{}, variables, opts)
  end

  def validate(%Definition{} = definition, variables, opts) do
    with {:ok, version} <- resolve_version(definition, "default", opts) do
      VariableValidator.validate(version.variable_schema || %{}, variables, opts)
    end
  end

  def validate(prompt_ref, variables, opts) do
    with {:ok, definition} <- resolve_definition(prompt_ref, []),
         {:ok, version} <- resolve_version(definition, "default", opts) do
      VariableValidator.validate(version.variable_schema || %{}, variables, opts)
    end
  end

  @doc "See `Prismatic.PromptLibrary.render/3`."
  @spec render(term(), map(), keyword()) ::
          {:ok, [%{role: atom(), content: String.t()}]} | {:error, Error.t()}
  def render(prompt_ref, variables, opts \\ [])

  def render(%Version{} = version, variables, opts) do
    Renderer.render(version, variables, opts)
  end

  def render(prompt_ref, variables, opts) do
    version_ref = Keyword.get(opts, :version, "default")

    with {:ok, definition} <- resolve_definition(prompt_ref, []),
         {:ok, version} <- resolve_version(definition, version_ref, opts) do
      Renderer.render(version, variables, opts)
    end
  end

  # --- default pointer rollback ---

  @doc "See `Prismatic.PromptLibrary.rollback_default/3`."
  @spec rollback_default(term(), term(), map()) :: {:ok, Definition.t()} | {:error, Error.t()}
  def rollback_default(prompt_ref, version_ref, _actor_context \\ %{}) do
    with {:ok, definition} <- resolve_definition(prompt_ref, []),
         {:ok, version} <- resolve_version(definition, version_ref, allow_draft: true) do
      if version.state == "published" do
        definition
        |> Ecto.Changeset.change(default_version_id: version.id)
        |> Repo.update()
        |> handle_write()
      else
        {:error,
         Error.new(
           :invalid_status_transition,
           "cannot roll the default pointer back to a non-published version",
           details: %{state: version.state, version: version.version}
         )}
      end
    end
  end

  # --- stubs (integration deferred — see @moduledoc) ---

  @doc "See `Prismatic.PromptLibrary.execute/3`."
  @spec execute(term(), map(), keyword()) :: {:error, Error.t()}
  def execute(_prompt_ref, _variables, _execution_opts \\ []) do
    # TODO(phase integration): wire to the Phase 4 execution + Phase 5 caching
    # subsystems once those parallel agents' modules land and integration begins.
    {:error, Error.new(:not_found, "not yet wired - Phase 4/5/8 integration pending")}
  end

  @doc "See `Prismatic.PromptLibrary.evaluate/3`."
  @spec evaluate(term(), term(), keyword()) :: {:error, Error.t()}
  def evaluate(_prompt_ref, _dataset_ref, _opts \\ []) do
    # TODO(phase integration): wire to the Phase 8 evaluation subsystem once that
    # parallel agent's modules land and integration begins.
    {:error, Error.new(:not_found, "not yet wired - Phase 4/5/8 integration pending")}
  end

  # =====================================================================
  # Private: reference resolution
  # =====================================================================

  @spec resolve_definition(term(), keyword()) :: {:ok, Definition.t()} | {:error, Error.t()}
  defp resolve_definition(%Definition{} = definition, opts),
    do: {:ok, maybe_preload(definition, opts)}

  defp resolve_definition(ref, opts) when is_binary(ref) do
    case fetch_definition(ref, opts) do
      nil ->
        {:error, Error.new(:not_found, "prompt definition not found", details: %{ref: ref})}

      %Definition{} = definition ->
        {:ok, maybe_preload(definition, opts)}
    end
  end

  defp resolve_definition(ref, _opts) do
    {:error,
     Error.new(:not_found, "prompt reference must be a UUID id or slug string",
       details: %{ref: inspect(ref)}
     )}
  end

  defp fetch_definition(ref, opts) do
    fetch_definition_by_uuid(ref) || fetch_definition_by_slug(ref, opts)
  end

  defp fetch_definition_by_uuid(ref) do
    case Ecto.UUID.cast(ref) do
      {:ok, uuid} -> Repo.get(Definition, uuid)
      :error -> nil
    end
  end

  defp fetch_definition_by_slug(ref, opts) do
    query = from(d in Definition, where: d.slug == ^ref, order_by: [asc: d.inserted_at], limit: 1)

    query =
      case Keyword.get(opts, :tenant_id) do
        nil -> query
        tenant_id -> from(d in query, where: d.tenant_id == ^tenant_id)
      end

    Repo.one(query)
  end

  @spec resolve_version(Definition.t(), term(), keyword()) ::
          {:ok, Version.t()} | {:error, Error.t()}
  defp resolve_version(%Definition{} = definition, "default", opts) do
    case definition.default_version_id do
      nil ->
        version_not_found(definition, "default")

      id ->
        case Repo.get(Version, id) do
          nil -> version_not_found(definition, "default")
          %Version{} = version -> filter_draft(version, definition, opts)
        end
    end
  end

  defp resolve_version(%Definition{} = definition, "latest", _opts) do
    query =
      from(v in Version,
        where: v.prompt_definition_id == ^definition.id and v.state == "published",
        order_by: [desc: v.inserted_at, desc: v.published_at],
        limit: 1
      )

    case Repo.one(query) do
      nil -> version_not_found(definition, "latest")
      %Version{} = version -> {:ok, version}
    end
  end

  defp resolve_version(%Definition{} = definition, version_ref, opts)
       when is_binary(version_ref) do
    version =
      fetch_version_by_uuid(definition, version_ref) ||
        fetch_version_by_label(definition, version_ref)

    case version do
      nil -> version_not_found(definition, version_ref)
      %Version{} = v -> filter_draft(v, definition, opts)
    end
  end

  defp resolve_version(%Definition{} = definition, version_ref, _opts) do
    version_not_found(definition, inspect(version_ref))
  end

  defp fetch_version_by_uuid(definition, ref) do
    case Ecto.UUID.cast(ref) do
      {:ok, uuid} -> Repo.get_by(Version, id: uuid, prompt_definition_id: definition.id)
      :error -> nil
    end
  end

  defp fetch_version_by_label(definition, label) do
    Repo.one(
      from(v in Version,
        where: v.prompt_definition_id == ^definition.id and v.version == ^label,
        limit: 1
      )
    )
  end

  # Draft versions are only returned when the caller explicitly declares intent
  # via `opts[:allow_draft]` (an authorization concern deferred to a later phase,
  # but the interface already supports the caller stating intent).
  defp filter_draft(%Version{state: "draft"} = version, definition, opts) do
    if Keyword.get(opts, :allow_draft, false) do
      {:ok, version}
    else
      version_not_found(definition, version.version)
    end
  end

  defp filter_draft(%Version{} = version, _definition, _opts), do: {:ok, version}

  defp version_not_found(definition, ref) do
    {:error,
     Error.new(:version_not_found, "prompt version not found",
       details: %{prompt_definition_id: definition.id, version_ref: ref}
     )}
  end

  defp maybe_preload(record, opts) do
    case Keyword.get(opts, :preload) do
      nil -> record
      [] -> record
      preloads -> Repo.preload(record, preloads)
    end
  end

  # =====================================================================
  # Private: query building (list / search)
  # =====================================================================

  defp apply_filters(query, filters) when is_map(filters) do
    query
    |> filter_eq(:status, fetch(filters, :status))
    |> filter_eq(:category, fetch(filters, :category))
    |> filter_eq(:visibility, fetch(filters, :visibility))
    |> filter_tags(fetch(filters, :tags))
  end

  defp apply_filters(query, _filters), do: query

  defp filter_eq(query, _field, nil), do: query

  defp filter_eq(query, field, value) do
    from(d in query, where: field(d, ^field) == ^value)
  end

  defp filter_tags(query, tags) when is_list(tags) and tags != [] do
    # Any-overlap: match a definition whose tags array intersects the filter set.
    from(d in query, where: fragment("? && ?", d.tags, ^tags))
  end

  defp filter_tags(query, _tags), do: query

  defp apply_search(query, search) when is_binary(search) and search != "" do
    like = "%" <> escape_like(search) <> "%"

    from(d in query,
      where: ilike(d.name, ^like) or ilike(d.description, ^like) or ilike(d.slug, ^like)
    )
  end

  defp apply_search(query, _search), do: query

  defp escape_like(term) do
    term
    |> String.replace("\\", "\\\\")
    |> String.replace("%", "\\%")
    |> String.replace("_", "\\_")
  end

  defp paginate(pagination) when is_map(pagination) do
    {normalize_limit(fetch(pagination, :limit)), normalize_offset(fetch(pagination, :offset))}
  end

  defp paginate(_pagination), do: {@default_limit, 0}

  defp normalize_limit(n) when is_integer(n) and n > 0, do: min(n, @max_limit)
  defp normalize_limit(_), do: @default_limit

  defp normalize_offset(n) when is_integer(n) and n >= 0, do: n
  defp normalize_offset(_), do: 0

  # =====================================================================
  # Private: attrs / actor plumbing
  # =====================================================================

  defp apply_actor(attrs, actor_context) when is_map(attrs) and is_map(actor_context) do
    overrides =
      %{}
      |> maybe_put_actor(:owner_id, actor_context)
      |> maybe_put_actor(:tenant_id, actor_context)

    merge_attrs(attrs, overrides)
  end

  defp apply_actor(attrs, _actor_context), do: attrs

  defp maybe_put_actor(acc, key, ctx) do
    case Map.get(ctx, key) do
      nil -> acc
      value -> Map.put(acc, key, value)
    end
  end

  defp put_ref(attrs, key, value) when is_map(attrs) do
    merge_attrs(attrs, %{key => value})
  end

  # Merge `overrides` (atom-keyed) into `attrs`, preserving the key style of
  # `attrs` so we never build a mixed atom/string-keyed map that `Ecto.cast`
  # would reject.
  defp merge_attrs(attrs, overrides) when map_size(overrides) == 0, do: attrs

  defp merge_attrs(attrs, overrides) do
    if string_keyed?(attrs) do
      Map.merge(attrs, Map.new(overrides, fn {k, v} -> {Atom.to_string(k), v} end))
    else
      Map.merge(attrs, overrides)
    end
  end

  defp string_keyed?(map), do: Enum.any?(map, fn {k, _v} -> is_binary(k) end)

  defp fetch(map, key) when is_map(map) do
    case Map.fetch(map, key) do
      {:ok, value} -> value
      :error -> Map.get(map, Atom.to_string(key))
    end
  end

  defp fetch(_map, _key), do: nil

  # =====================================================================
  # Private: changeset -> typed Error mapping
  # =====================================================================

  defp handle_write({:ok, record}), do: {:ok, record}

  defp handle_write({:error, %Ecto.Changeset{} = changeset}),
    do: {:error, changeset_error(changeset)}

  defp changeset_error(changeset) do
    Error.new(classify_changeset(changeset), "changeset validation failed",
      details: %{changeset_errors: traverse(changeset)}
    )
  end

  defp classify_changeset(changeset) do
    cond do
      meta?(changeset, :validation, :invalid_status_transition) -> :invalid_status_transition
      meta?(changeset, :validation, :invalid_variable_schema) -> :invalid_variable_schema
      Keyword.has_key?(changeset.errors, :variable_schema) -> :invalid_variable_schema
      constraint_error?(changeset) -> :conflict
      true -> :conflict
    end
  end

  defp meta?(changeset, key, value) do
    Enum.any?(changeset.errors, fn {_field, {_msg, opts}} -> Keyword.get(opts, key) == value end)
  end

  defp constraint_error?(changeset) do
    Enum.any?(changeset.errors, fn {_field, {_msg, opts}} ->
      Keyword.has_key?(opts, :constraint)
    end)
  end

  defp traverse(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _whole, key ->
        opts |> Keyword.get(safe_atom(key), key) |> to_string()
      end)
    end)
  end

  defp safe_atom(key) do
    String.to_existing_atom(key)
  rescue
    ArgumentError -> :__unknown__
  end
end
