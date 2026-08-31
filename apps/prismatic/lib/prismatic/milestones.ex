# DOCS:NO_DOCTEST_OK - Facade over filesystem specs and the GitLab adapter; every function performs I/O. Behaviour is covered by test/prismatic/milestones_test.exs
defmodule Prismatic.Milestones do
  @moduledoc """
  Milestone execution protocol — the planning plane over GitLab.

  A milestone is an executable specification: intent, scope, decisions,
  risks, acceptance, evidence, doctrine applicability, an execution policy and
  an issue DAG. This module is the entry point used by the `mix milestone.*`
  tasks and the `/milestone` skill:

      {:ok, spec, path} = Prismatic.Milestones.load("my-milestone")
      validation = Prismatic.Milestones.validate(spec)
      {:ok, status} = Prismatic.Milestones.status(spec, remote: true)
      {:ok, ops, validation, remote} = Prismatic.Milestones.plan(spec)
      {:ok, result} = Prismatic.Milestones.sync(spec, path)

  GitLab remains the system of record; everything here is a typed projection.
  See `docs/architecture/milestones/README.md` and ADR-0112.
  """

  alias Prismatic.Milestones.{Execution, Spec, Validation, Validator}
  alias Prismatic.Milestones.GitLab.{Cache, Projection, Reconcile}
  alias Prismatic.Milestones.GitLab.Reconcile.State
  alias Prismatic.Milestones.Spec.Loader

  @typedoc "What `status/2` reports."
  @type status :: %{
          validation: Validation.t(),
          remote: State.t() | nil,
          execution: %{String.t() => map()},
          cache: Cache.t() | nil
        }

  @doc "Loads a spec by key or path (see `Prismatic.Milestones.Spec.Loader.load/1`)."
  @spec load(String.t()) :: {:ok, Spec.t(), Path.t()} | {:error, Loader.load_error()}
  def load(key_or_path), do: Loader.load(key_or_path)

  @doc "Compiles the spec locally (no GitLab access)."
  @spec validate(Spec.t(), keyword()) :: Validation.t()
  def validate(%Spec{} = spec, opts \\ []), do: Validator.validate(spec, opts)

  @doc """
  Inspects a milestone: validation, readiness, execution plan for ready
  issues and — with `remote: true` — the reconciled GitLab state (done and
  human-blocked issues feed readiness; drift is reported).

  Options: `:remote`, `:client`, `:client_opts`, `:cache_path`, `:executors`.
  """
  @spec status(Spec.t(), keyword()) :: {:ok, status()} | {:error, term()}
  def status(%Spec{} = spec, opts \\ []) do
    with {:ok, remote} <- maybe_reconcile(spec, opts) do
      done = if remote, do: Reconcile.done(remote), else: MapSet.new()
      blocked = if remote, do: Reconcile.blocked(remote), else: %{}
      validation = Validator.validate(spec, done: done, blocked: blocked)
      executors = Keyword.get_lazy(opts, :executors, &Execution.configured_executors/0)
      {:ok, cache} = read_cache(opts)

      {:ok,
       %{
         validation: validation,
         remote: remote,
         execution: Execution.plan(spec, validation.ready, executors),
         cache: cache
       }}
    end
  end

  @doc "Rendered milestone and issue bodies without touching GitLab."
  @spec preview(Spec.t(), keyword()) :: map()
  def preview(%Spec{} = spec, opts \\ []), do: Projection.preview(spec, opts)

  @doc """
  Dry run: reconciles GitLab and returns the operations `sync/3` would
  execute, without mutating anything.
  """
  @spec plan(Spec.t(), keyword()) ::
          {:ok, [Projection.op()], Validation.t(), State.t()} | {:error, term()}
  def plan(%Spec{} = spec, opts \\ []) do
    with {:ok, remote} <- Reconcile.fetch(spec, client_opts(opts)),
         {:ok, ops, validation} <- Projection.plan(spec, remote, opts) do
      {:ok, ops, validation, remote}
    end
  end

  @doc """
  Projects the spec into GitLab (create/update milestone and issues, links)
  and writes the projection cache next to the spec file.
  """
  @spec sync(Spec.t(), Path.t() | nil, keyword()) ::
          {:ok, %{ops: [map()], state: State.t(), cache: Cache.t()}} | {:error, term()}
  def sync(%Spec{} = spec, spec_path, opts \\ []) do
    cache_path =
      Keyword.get_lazy(opts, :cache_path, fn -> spec_path && Loader.cache_path(spec_path) end)

    Projection.apply(spec, Keyword.put(opts, :cache_path, cache_path))
  end

  # -- private ------------------------------------------------------------------

  defp maybe_reconcile(spec, opts) do
    if Keyword.get(opts, :remote, false) do
      Reconcile.fetch(spec, client_opts(opts))
    else
      {:ok, nil}
    end
  end

  defp client_opts(opts), do: Keyword.take(opts, [:client, :client_opts, :now])

  defp read_cache(opts) do
    case Keyword.get(opts, :cache_path) do
      nil -> {:ok, nil}
      path -> Cache.read(path)
    end
  end
end
