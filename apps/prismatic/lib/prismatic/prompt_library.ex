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

  ## Not-yet-wired entry points

  `execute/3` and `evaluate/3` are **stubs**. The execution (Phase 4), caching
  (Phase 5) and evaluation (Phase 8) subsystems are being built in parallel and
  their integration is a later, non-parallel step, so these functions currently
  return
  `{:error, %Prismatic.PromptLibrary.Error{code: :not_found, message: "not yet
  wired - Phase 4/5/8 integration pending"}}`. They deliberately do not reference
  the not-yet-existing modules.

  See `Prismatic.PromptLibrary.Context` for per-function semantics and the full
  list of documented gaps (notably the `deprecate/4`
  reason/replacement-persistence gap).
  """

  alias Prismatic.PromptLibrary.Context
  alias Prismatic.PromptLibrary.Definition
  alias Prismatic.PromptLibrary.Error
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
  STUB — execution integration pending (Phase 4/5).

  Returns `{:error, %Prismatic.PromptLibrary.Error{code: :not_found}}` with the
  message `"not yet wired - Phase 4/5/8 integration pending"`.
  """
  @spec execute(term(), map(), keyword()) :: {:error, Error.t()}
  def execute(prompt_ref, variables, execution_opts \\ []),
    do: Context.execute(prompt_ref, variables, execution_opts)

  @doc """
  STUB — evaluation integration pending (Phase 8).

  Returns `{:error, %Prismatic.PromptLibrary.Error{code: :not_found}}` with the
  message `"not yet wired - Phase 4/5/8 integration pending"`.
  """
  @spec evaluate(term(), term(), keyword()) :: {:error, Error.t()}
  def evaluate(prompt_ref, dataset_ref, opts \\ []),
    do: Context.evaluate(prompt_ref, dataset_ref, opts)
end
