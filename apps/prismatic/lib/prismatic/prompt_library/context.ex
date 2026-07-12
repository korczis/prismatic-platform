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
  ## Cache integration (execute/3 pipeline)

  `execute/3` (and, via the shared `run_execution/3` pipeline, each per-case
  execution inside `evaluate/3`) is wired to the `Cache.*` layers. All three
  integration points are governed by an `execution_opts[:cache_policy]`
  (`Cache.Policy.t()`, default `Cache.Policy.default/0`); `mode: :bypass` opts out
  of every cache concern entirely.

  1. **Definition/version lookup cache** — wired into `resolve_execution_version/2`
     (the resolver shared by `execute/3` and `evaluate/3`, and *only* that path —
     the CRUD-facing `get/2`, `get_version/3`, `render/3`, `validate/3` deliberately
     resolve straight from the DB so their read semantics stay unambiguous). Keyed
     by the caller-supplied `{prompt_ref, version_ref}` (the exact strings this
     function already looks up by), so within the lookup cache's TTL a repeat
     `execute/3` for the same ref skips the `resolve_definition`/`resolve_version`
     DB queries. `mode` semantics: `:bypass`/`:write_only`/`:refresh` skip the
     read, `:bypass`/`:read_only` skip the write.

  2. **Render cache** — wraps the `Renderer.render/3` call in `run_execution/3`.
     A version whose `variable_schema` declares ANY sensitive variable is NEVER
     render-cached (`RenderCache.cacheable?/1`), regardless of policy — this is not
     policy-overridable. The cache key is `RenderCacheKey.compute/3` over the
     **raw supplied variables** (not the post-`VariableValidator` resolved map):
     `Renderer.render/3` is the only render entry point and does not expose its
     internal resolved-variables step, so keying on the resolved map would force a
     redundant second validation pass. The raw map is a valid (if slightly coarser)
     key — identical raw inputs for the same version always produce the same key
     and therefore a byte-identical cached render; two distinct raw inputs that
     happen to resolve identically simply miss and both render fresh (a lost dedup
     opportunity, never a wrong answer). On write the entry is indexed by the
     version's `content_hash` for targeted invalidation (a nil hash on a draft
     version is simply not indexed).

  3. **Single-flight** — wraps the `Executor.execute/3` provider call in
     `SingleFlight.run/3`, keyed by a SHA-256 over the full canonicalised
     `ExecutionRequest` (messages + provider + model + generation params), so two
     *concurrent* identical executions coalesce into exactly ONE provider call.
     This is call-level dedup of overlapping work, NOT a response cache: a second
     *sequential* identical `execute/3` (after the first already returned) re-runs
     the provider. Single-flight is always on except under `mode: :bypass`.

  **Graceful degradation**: the `Cache.*` GenServers are not (yet) in this app's
  supervision tree. Every cache touch here is defensive — `LookupCache`/
  `RenderCache` calls hit ETS directly and raise `ArgumentError` when their tables
  do not exist, so they are wrapped in `safe_cache/2`, which treats any such
  failure as "cache absent" (a read miss / a no-op write). `SingleFlight.run/3`
  already degrades to direct execution when its coordinator is not running. A
  missing cache backend therefore only changes cost/latency, never the result of
  `execute/3`.
  * **evaluate/3 dataset loading**: `dataset_ref` is, in this build, simply a
    caller-supplied `[Evaluation.Case.t()]` list. There is no dataset-file
    loading/persistence layer yet; a non-list `dataset_ref` returns an
    `:evaluation_error` rather than guessing a file format.
  * **search/3**: this phase implements the "database lookup as source of truth"
    tier of the mission's search strategy — a plain SQL `ILIKE` scan over
    `name`/`description`/`slug`. The eventual Meilisearch projection is a
    separate, later concern and is NOT wired here.
  """

  import Ecto.Query

  alias Prismatic.PromptLibrary.Cache.LookupCache
  alias Prismatic.PromptLibrary.Cache.Policy
  alias Prismatic.PromptLibrary.Cache.RenderCache
  alias Prismatic.PromptLibrary.Cache.SingleFlight
  alias Prismatic.PromptLibrary.ContentHash
  alias Prismatic.PromptLibrary.Definition
  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.Evaluation.Case
  alias Prismatic.PromptLibrary.Evaluation.Run
  alias Prismatic.PromptLibrary.Execution.Executor
  alias Prismatic.PromptLibrary.Execution.Result
  alias Prismatic.PromptLibrary.ExecutionRequest
  alias Prismatic.PromptLibrary.Providers.Registry
  alias Prismatic.PromptLibrary.RenderCacheKey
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

  # --- execution (Phase 4/5/8 integration) ---

  @doc "See `Prismatic.PromptLibrary.execute/3`."
  @spec execute(term(), map(), keyword()) :: {:ok, Result.t()} | {:error, Error.t()}
  def execute(prompt_ref, variables, execution_opts \\ []) do
    with {:ok, version} <- resolve_execution_version(prompt_ref, execution_opts) do
      run_execution(version, variables, execution_opts)
    end
  end

  @doc "See `Prismatic.PromptLibrary.evaluate/3`."
  @spec evaluate(term(), [Case.t()] | term(), keyword()) ::
          {:ok, Run.Summary.t()} | {:error, Error.t()}
  def evaluate(prompt_ref, dataset_ref, opts \\ [])

  def evaluate(prompt_ref, cases, opts) when is_list(cases) do
    with {:ok, version} <- resolve_execution_version(prompt_ref, opts) do
      execute_fn = fn variables -> execute_for_evaluation(version, variables, opts) end
      run_opts = Keyword.take(opts, [:max_concurrency, :case_timeout_ms, :custom_registry])
      {:ok, Run.run(cases, execute_fn, run_opts)}
    end
  end

  def evaluate(_prompt_ref, _dataset_ref, _opts) do
    {:error,
     Error.new(
       :evaluation_error,
       "dataset_ref must be a list of Evaluation.Case structs in this build"
     )}
  end

  # =====================================================================
  # Private: execution pipeline (shared by execute/3 and evaluate/3)
  # =====================================================================

  # Resolves `prompt_ref` to a `Version` using the exact same semantics `render/3`
  # uses: the `opts[:version]` ref (default `"default"`), respecting
  # `opts[:allow_draft]`. An already-resolved `%Version{}` is passed straight
  # through so a caller (e.g. evaluate/3) can resolve once and reuse.
  #
  # Lookup-cache integration point (see @moduledoc §"Cache integration"): a cache
  # hit returns the cached `%Version{}` and skips the DB resolution entirely; a
  # miss resolves from the DB exactly as before, then populates the cache. Both
  # sides respect `opts[:cache_policy].mode`; a missing/failed cache backend
  # degrades to "always miss / no-op write" via `safe_cache/2`.
  @spec resolve_execution_version(term(), keyword()) ::
          {:ok, Version.t()} | {:error, Error.t()}
  defp resolve_execution_version(%Version{} = version, _opts), do: {:ok, version}

  defp resolve_execution_version(prompt_ref, opts) do
    version_ref = Keyword.get(opts, :version, "default")
    policy = cache_policy(opts)

    case lookup_cache_read(prompt_ref, version_ref, policy) do
      {:hit, %Version{} = version} ->
        {:ok, version}

      :miss ->
        with {:ok, definition} <- resolve_definition(prompt_ref, []),
             {:ok, version} <- resolve_version(definition, version_ref, opts) do
          lookup_cache_write(prompt_ref, version_ref, version, policy)
          {:ok, version}
        end
    end
  end

  # The single render → request → executor pipeline, shared by execute/3 and the
  # per-case closure built in evaluate/3. Returns the Executor's result as-is.
  #
  # Two cache integration points live here (see @moduledoc §"Cache integration"):
  # the render cache wraps `Renderer.render/3`, and single-flight wraps the
  # `Executor.execute/3` provider call. Neither can change the observable result.
  @spec run_execution(Version.t(), map(), keyword()) ::
          {:ok, Result.t()} | {:error, Error.t()}
  defp run_execution(%Version{} = version, variables, execution_opts) do
    policy = cache_policy(execution_opts)

    with {:ok, messages} <- render_with_cache(version, variables, execution_opts, policy),
         {:ok, provider} <- resolve_provider(version, execution_opts),
         {:ok, provider_module} <- Registry.adapter_for(provider) do
      request = build_execution_request(version, messages, provider, execution_opts)
      execute_with_single_flight(request, provider_module, execution_opts, policy)
    end
  end

  # =====================================================================
  # Private: cache integration (Phase 5 wiring)
  # =====================================================================

  # Resolve the effective cache policy for this execution. A caller supplies an
  # explicit `%Policy{}`; anything else (including nil) falls back to the
  # conservative `Policy.default/0` (read-write, all layers, sensitive denied).
  @spec cache_policy(keyword()) :: Policy.t()
  defp cache_policy(opts) do
    case Keyword.get(opts, :cache_policy) do
      %Policy{} = policy -> policy
      _ -> Policy.default()
    end
  end

  # `mode` read/write gating:
  #   :read_write  -> read + write        :read_only   -> read only
  #   :write_only  -> write only          :refresh     -> write only (force miss)
  #   :bypass      -> neither
  @spec mode_reads?(Policy.mode()) :: boolean()
  defp mode_reads?(mode), do: mode in [:read_write, :read_only]

  @spec mode_writes?(Policy.mode()) :: boolean()
  defp mode_writes?(mode), do: mode in [:read_write, :write_only, :refresh]

  # A cache backend that is not started raises `ArgumentError` on its ETS access
  # (the tables are owned by a GenServer that isn't running). Treat that — and any
  # coordinator exit — as "cache unavailable" and return `fallback` (`:miss` for
  # reads, `:ok` for writes) so a missing backend never becomes a hard failure.
  @spec safe_cache((-> result), result) :: result when result: term()
  defp safe_cache(fun, fallback) do
    fun.()
  rescue
    ArgumentError -> fallback
  catch
    :exit, _reason -> fallback
  end

  # --- lookup cache (definition/version resolution) ---

  @spec lookup_cache_read(term(), term(), Policy.t()) :: {:hit, Version.t()} | :miss
  defp lookup_cache_read(prompt_ref, version_ref, %Policy{} = policy)
       when is_binary(prompt_ref) and is_binary(version_ref) do
    if mode_reads?(policy.mode) do
      safe_cache(fn -> LookupCache.get_version(prompt_ref, version_ref) end, :miss)
    else
      :miss
    end
  end

  defp lookup_cache_read(_prompt_ref, _version_ref, _policy), do: :miss

  @spec lookup_cache_write(term(), term(), Version.t(), Policy.t()) :: :ok
  defp lookup_cache_write(prompt_ref, version_ref, %Version{} = version, %Policy{} = policy)
       when is_binary(prompt_ref) and is_binary(version_ref) do
    if mode_writes?(policy.mode) do
      safe_cache(fn -> LookupCache.put_version(prompt_ref, version_ref, version) end, :ok)
    end

    :ok
  end

  defp lookup_cache_write(_prompt_ref, _version_ref, _version, _policy), do: :ok

  # --- render cache ---

  # Renders `version`, consulting/populating the render cache when the schema is
  # cacheable AND the policy's layer/mode allow it. A sensitive schema is never
  # cached (non-negotiable), so it renders fresh every time.
  @spec render_with_cache(Version.t(), map(), keyword(), Policy.t()) ::
          {:ok, [map()]} | {:error, Error.t()}
  defp render_with_cache(%Version{} = version, variables, opts, %Policy{} = policy) do
    schema = version.variable_schema || %{}

    if render_cache_eligible?(schema, variables, policy) do
      cached_render(version, variables, opts, policy)
    else
      Renderer.render(version, variables, opts)
    end
  end

  # Cache path is entered only when: variables is a map (a non-map fails inside
  # the Renderer with the correct error), the schema has NO sensitive variable
  # (RenderCache.cacheable?/1 — never policy-overridable), the policy targets the
  # render layer, and the policy is not a full bypass.
  @spec render_cache_eligible?(map(), term(), Policy.t()) :: boolean()
  defp render_cache_eligible?(schema, variables, %Policy{} = policy) do
    is_map(variables) and RenderCache.cacheable?(schema) and
      policy.layer in [:render, :all] and policy.mode != :bypass
  end

  @spec cached_render(Version.t(), map(), keyword(), Policy.t()) ::
          {:ok, [map()]} | {:error, Error.t()}
  defp cached_render(%Version{} = version, variables, opts, %Policy{} = policy) do
    key = RenderCacheKey.compute(version, variables, %{})

    case render_cache_read(key, policy) do
      {:hit, messages} ->
        {:ok, messages}

      :miss ->
        with {:ok, messages} <- Renderer.render(version, variables, opts) do
          render_cache_write(key, messages, version, policy)
          {:ok, messages}
        end
    end
  end

  @spec render_cache_read(String.t(), Policy.t()) :: {:hit, [map()]} | :miss
  defp render_cache_read(key, %Policy{} = policy) do
    if mode_reads?(policy.mode) do
      safe_cache(fn -> RenderCache.get(key) end, :miss)
    else
      :miss
    end
  end

  @spec render_cache_write(String.t(), [map()], Version.t(), Policy.t()) :: :ok
  defp render_cache_write(key, messages, %Version{} = version, %Policy{} = policy) do
    if mode_writes?(policy.mode) do
      safe_cache(
        fn ->
          RenderCache.put(key, messages,
            content_hash: version.content_hash,
            variable_schema: version.variable_schema
          )
        end,
        :ok
      )
    end

    :ok
  end

  # --- single-flight (provider-call coalescing) ---

  # Wrap the provider call in single-flight so N concurrent identical executions
  # coalesce to ONE provider call. Skipped entirely under `mode: :bypass`.
  # SingleFlight.run/3 self-degrades to direct execution when its coordinator is
  # not running, so no `safe_cache/2` wrapper is needed here.
  @spec execute_with_single_flight(ExecutionRequest.t(), module(), keyword(), Policy.t()) ::
          {:ok, Result.t()} | {:error, Error.t()}
  defp execute_with_single_flight(request, provider_module, opts, %Policy{mode: :bypass}) do
    Executor.execute(request, provider_module, opts)
  end

  defp execute_with_single_flight(request, provider_module, opts, %Policy{}) do
    key = single_flight_key(request)
    SingleFlight.run(key, fn -> Executor.execute(request, provider_module, opts) end, [])
  end

  # Deterministic key over everything that affects the actual provider call —
  # including the rendered messages — so two different variable substitutions can
  # never coalesce into a single call. Reuses the canonical order-independent
  # `ContentHash.canonicalize/1` so map key order never perturbs the key.
  @spec single_flight_key(ExecutionRequest.t()) :: String.t()
  defp single_flight_key(%ExecutionRequest{} = request) do
    digest =
      request
      |> Map.take([
        :messages,
        :provider,
        :model,
        :temperature,
        :top_p,
        :max_output_tokens,
        :stop,
        :response_contract,
        :timeout_ms
      ])
      |> ContentHash.canonicalize()
      |> Jason.encode!()
      |> then(&:crypto.hash(:sha256, &1))
      |> Base.encode16(case: :lower)

    "prompt_library_execute:" <> digest
  end

  # Adapts an `Execution.Result` into the actual-output map shape that
  # `Evaluation.Run.run/3`'s `execute_fn` contract expects.
  defp execute_for_evaluation(version, variables, opts) do
    case run_execution(version, variables, opts) do
      {:ok, %Result{} = result} ->
        {:ok,
         %{
           output: result.output,
           raw_text: result.raw_text,
           latency_ms: result.latency_ms,
           usage: result.usage,
           valid?: result.output_valid?
         }}

      {:error, %Error{}} = error ->
        error
    end
  end

  # Provider resolution precedence: explicit call-site `opts[:provider]` FIRST,
  # then the version's own `execution_defaults["provider"]`, then a hard
  # `:invalid_request` failure. There is deliberately NO platform-wide default
  # provider (no silent mock/default fallback).
  @spec resolve_provider(Version.t(), keyword()) :: {:ok, atom()} | {:error, Error.t()}
  defp resolve_provider(version, execution_opts) do
    case Keyword.get(execution_opts, :provider) do
      nil -> provider_from_defaults(version)
      provider -> coerce_provider(provider)
    end
  end

  defp provider_from_defaults(%Version{execution_defaults: defaults}) when is_map(defaults) do
    case Map.get(defaults, "provider") || Map.get(defaults, :provider) do
      nil -> {:error, no_provider_error()}
      provider -> coerce_provider(provider)
    end
  end

  defp provider_from_defaults(_version), do: {:error, no_provider_error()}

  defp no_provider_error do
    Error.new(
      :invalid_request,
      "no provider specified: pass execution_opts[:provider] or declare " <>
        "execution_defaults[\"provider\"] on the version"
    )
  end

  # An atom is passed through (Registry.adapter_for/1 validates it — an unknown
  # atom bubbles up as :provider_not_configured, we never fabricate a module).
  # A string (the JSONB-backed execution_defaults case) is converted to an atom
  # ONLY via a lookup against the Registry's closed allowlist — never via
  # String.to_atom/1 on unbounded input (ZERO doctrine: UNSAFE_ATOM).
  defp coerce_provider(provider) when is_atom(provider), do: {:ok, provider}

  defp coerce_provider(provider) when is_binary(provider) do
    known = Registry.list_providers()

    case Enum.find(known, fn atom -> Atom.to_string(atom) == provider end) do
      nil ->
        {:error,
         Error.new(:provider_not_configured, "unknown provider #{inspect(provider)}",
           details: %{provider: provider, known: known}
         )}

      atom ->
        {:ok, atom}
    end
  end

  defp coerce_provider(provider) do
    {:error,
     Error.new(:invalid_request, "provider must be an atom or string",
       details: %{provider: inspect(provider)}
     )}
  end

  defp build_execution_request(%Version{} = version, messages, provider, execution_opts) do
    defaults = version.execution_defaults || %{}

    %ExecutionRequest{
      messages: messages,
      provider: provider,
      model: param(execution_opts, :model, defaults, "model"),
      temperature: param(execution_opts, :temperature, defaults, "temperature"),
      top_p: param(execution_opts, :top_p, defaults, "top_p"),
      max_output_tokens: param(execution_opts, :max_output_tokens, defaults, "max_output_tokens"),
      timeout_ms: param(execution_opts, :timeout_ms, defaults, "timeout_ms") || 30_000,
      response_contract: version.output_contract,
      prompt_definition_id: version.prompt_definition_id,
      prompt_version_id: version.id
    }
  end

  # Call-site `opts[key]` wins; otherwise fall back to the version's
  # `execution_defaults` (string-keyed, as it comes from a JSONB column); else nil.
  defp param(opts, opt_key, defaults, string_key) do
    case Keyword.fetch(opts, opt_key) do
      {:ok, value} -> value
      :error -> Map.get(defaults, string_key)
    end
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
