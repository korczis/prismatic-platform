defmodule Prismatic.PromptLibrary do
  @moduledoc """
  Canonical public API facade for the Prompt Library subsystem (Phase 7).

  This module is the **stable, focused public surface** of the Prompt Library.
  It is a thin facade: every function delegates to
  `Prismatic.PromptLibrary.Context`, which holds the Ecto-backed implementation.
  Keeping the surface here small and delegation-only means the implementation can
  evolve without churning every caller (standard Phoenix context convention).

  ## Return contract

  Every public function returns `{:ok, term}` on success or
  `{:error, %Prismatic.PromptLibrary.Error{}}` on failure. Functions never raise
  for a recoverable condition, and never leak a raw `%Ecto.Changeset{}` or a bare
  string to callers — changeset failures are mapped into a typed `Error` whose
  `details` carry a plain `changeset_errors` map.

  ## References

  A `prompt_ref` is either a UUID-shaped definition `id` or a `slug`. A
  `version_ref` is either a UUID-shaped version `id`, an exact `version` string,
  or one of the special refs `"default"` / `"latest"` (`"latest"` resolves
  chronologically by `inserted_at`, not by lexicographic version-string order).

  ## Execution & evaluation

  `execute/3` renders a version, resolves a provider (call-site override →
  version `execution_defaults` → hard `:invalid_request` failure; no silent
  default provider), and runs the synchronous `Execution.Executor`, returning
  `{:ok, %Execution.Result{}}`. Caching integration is deferred — see
  `Prismatic.PromptLibrary.Cache.*`, not yet wired into this path.

  `evaluate/3` takes a caller-supplied `[Evaluation.Case.t()]` list (no
  dataset-file loading layer exists yet — a non-list `dataset_ref` returns an
  `:evaluation_error`), runs every case through `execute/3`'s pipeline, and
  returns `{:ok, %Evaluation.Run.Summary{}}`.

  See `Prismatic.PromptLibrary.Context` for per-function semantics and the full
  list of documented gaps (notably the `deprecate/4`
  reason/replacement-persistence gap).
  """

  alias Prismatic.PromptLibrary.Context
  alias Prismatic.PromptLibrary.Definition
  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.Evaluation.Case
  alias Prismatic.PromptLibrary.Evaluation.Run
  alias Prismatic.PromptLibrary.Execution.Result
  alias Prismatic.PromptLibrary.Version

  @doc """
  Creates a new prompt `Definition` (starts in `draft` status).

  `owner_id`/`tenant_id` are taken from `actor_context` when present.
  """
  @spec create_definition(map(), map()) :: {:ok, Definition.t()} | {:error, Error.t()}
  def create_definition(attrs, actor_context \\ %{}),
    do: Context.create_definition(attrs, actor_context)

  @doc "Creates a new draft `Version` under the definition addressed by `prompt_ref`."
  @spec create_version(term(), map(), map()) :: {:ok, Version.t()} | {:error, Error.t()}
  def create_version(prompt_ref, attrs, actor_context \\ %{}),
    do: Context.create_version(prompt_ref, attrs, actor_context)

  @doc """
  Publishes the draft version `version_ref` of `prompt_ref`.

  The first published version of a definition automatically becomes its default;
  later publishes do not change the default pointer (use `rollback_default/3`).
  """
  @spec publish(term(), term(), map()) :: {:ok, Version.t()} | {:error, Error.t()}
  def publish(prompt_ref, version_ref, actor_context \\ %{}),
    do: Context.publish(prompt_ref, version_ref, actor_context)

  @doc """
  Transitions the definition `prompt_ref` to `deprecated`.

  See `Prismatic.PromptLibrary.Context` for the documented gap: `reason` and
  `replacement_ref` are accepted but not yet persisted (no schema column).
  """
  @spec deprecate(term(), String.t() | nil, term(), map()) ::
          {:ok, Definition.t()} | {:error, Error.t()}
  def deprecate(prompt_ref, reason, replacement_ref \\ nil, actor_context \\ %{}),
    do: Context.deprecate(prompt_ref, reason, replacement_ref, actor_context)

  @doc "Transitions the definition `prompt_ref` to `archived`."
  @spec archive(term(), map()) :: {:ok, Definition.t()} | {:error, Error.t()}
  def archive(prompt_ref, actor_context \\ %{}), do: Context.archive(prompt_ref, actor_context)

  @doc "Fetches a `Definition` by UUID id or slug. Supports `opts[:preload]` and `opts[:tenant_id]`."
  @spec get(term(), keyword()) :: {:ok, Definition.t()} | {:error, Error.t()}
  def get(prompt_ref, opts \\ []), do: Context.get(prompt_ref, opts)

  @doc """
  Fetches a `Version` of `prompt_ref` by version string, UUID id, or the special
  refs `"default"` / `"latest"`. Drafts require `opts[:allow_draft]`.
  """
  @spec get_version(term(), term(), keyword()) :: {:ok, Version.t()} | {:error, Error.t()}
  def get_version(prompt_ref, version_ref, opts \\ []),
    do: Context.get_version(prompt_ref, version_ref, opts)

  @doc "Lists definitions with optional filters and pagination."
  @spec list(map(), map()) :: {:ok, %{items: [Definition.t()], total: non_neg_integer()}}
  def list(filters \\ %{}, pagination \\ %{}), do: Context.list(filters, pagination)

  @doc """
  Database `ILIKE` search over `name`/`description`/`slug` (source-of-truth tier;
  the Meilisearch projection is a later, separate concern).
  """
  @spec search(String.t(), map(), map()) ::
          {:ok, %{items: [Definition.t()], total: non_neg_integer()}}
  def search(query, filters \\ %{}, pagination \\ %{}),
    do: Context.search(query, filters, pagination)

  @doc "Validates `variables` against a prompt/version's variable schema."
  @spec validate(term(), map(), keyword()) :: {:ok, map()} | {:error, Error.t()}
  def validate(prompt_or_version, variables, opts \\ []),
    do: Context.validate(prompt_or_version, variables, opts)

  @doc "Renders a prompt version into ordered role/content messages."
  @spec render(term(), map(), keyword()) ::
          {:ok, [%{role: atom(), content: String.t()}]} | {:error, Error.t()}
  def render(prompt_ref, variables, opts \\ []), do: Context.render(prompt_ref, variables, opts)

  @doc "Points a definition's default at an already-published `version_ref`."
  @spec rollback_default(term(), term(), map()) :: {:ok, Definition.t()} | {:error, Error.t()}
  def rollback_default(prompt_ref, version_ref, actor_context \\ %{}),
    do: Context.rollback_default(prompt_ref, version_ref, actor_context)

  @doc """
  Renders and executes `prompt_ref` against a provider, returning
  `{:ok, %Prismatic.PromptLibrary.Execution.Result{}}`.

  Provider/model/params precedence: `execution_opts` (`:provider`, `:model`,
  `:temperature`, `:top_p`, `:max_output_tokens`, `:timeout_ms`) → the version's
  `execution_defaults` → for the provider, a hard `:invalid_request` error (no
  silent default provider). Render, provider-resolution and execution errors
  bubble through unchanged.
  """
  @spec execute(term(), map(), keyword()) :: {:ok, Result.t()} | {:error, Error.t()}
  def execute(prompt_ref, variables, execution_opts \\ []),
    do: Context.execute(prompt_ref, variables, execution_opts)

  @doc """
  Runs a golden-dataset evaluation of `prompt_ref` over `dataset_ref`, returning
  `{:ok, %Prismatic.PromptLibrary.Evaluation.Run.Summary{}}`.

  In this build `dataset_ref` must be a `[Prismatic.PromptLibrary.Evaluation.Case.t()]`
  list (no dataset-file loading layer yet); anything else returns an
  `:evaluation_error`. Passes through `opts[:max_concurrency]`,
  `opts[:case_timeout_ms]` and `opts[:custom_registry]`.
  """
  @spec evaluate(term(), [Case.t()] | term(), keyword()) ::
          {:ok, Run.Summary.t()} | {:error, Error.t()}
  def evaluate(prompt_ref, dataset_ref, opts \\ []),
    do: Context.evaluate(prompt_ref, dataset_ref, opts)
end
