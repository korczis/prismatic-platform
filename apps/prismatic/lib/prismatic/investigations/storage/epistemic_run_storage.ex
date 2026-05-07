defmodule Prismatic.Investigations.Storage.EpistemicRunStorage do
  @moduledoc """
  Storage operations for EpistemicRuns with progress tracking.

  Provides unified interface for EpistemicRun CRUD operations with real-time
  progress updates and status monitoring.
  """

  alias Prismatic.{Investigations.EpistemicRun, Repo}
  alias PrismaticStorage

  @type run_id :: Ecto.UUID.t()
  @type case_id :: Ecto.UUID.t()
  @type status :: EpistemicRun.status()

  @doc """
  Create new epistemic run.

  ## Examples

      iex> EpistemicRunStorage.create(%{case_id: case_id})
      {:ok, %EpistemicRun{}}

      iex> EpistemicRunStorage.create(%{invalid: "data"})
      {:error, %Ecto.Changeset{}}
  """
  @spec create(map()) :: {:ok, EpistemicRun.t()} | {:error, Ecto.Changeset.t()}
  def create(attrs) do
    %EpistemicRun{}
    |> EpistemicRun.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Get run by ID.

  ## Examples

      iex> EpistemicRunStorage.get("uuid")
      {:ok, %EpistemicRun{}}

      iex> EpistemicRunStorage.get("nonexistent")
      {:error, :not_found}
  """
  @spec get(run_id()) :: {:ok, EpistemicRun.t()} | {:error, :not_found}
  def get(id) do
    case Repo.get(EpistemicRun, id) do
      nil -> {:error, :not_found}
      run -> {:ok, run}
    end
  end

  @doc """
  Start run - transition to initializing.

  ## Examples

      iex> EpistemicRunStorage.start(run_id)
      {:ok, %EpistemicRun{status: :initializing}}

      iex> EpistemicRunStorage.start("nonexistent")
      {:error, :not_found}
  """
  @spec start(run_id()) :: {:ok, EpistemicRun.t()} | {:error, :not_found | Ecto.Changeset.t()}
  def start(run_id) do
    with {:ok, run} <- get(run_id) do
      run
      |> EpistemicRun.start()
      |> Repo.update()
      |> broadcast_update()
    end
  end

  @doc """
  Update run progress with real-time broadcast.

  ## Examples

      iex> EpistemicRunStorage.update_progress(run_id, :collecting, 50)
      {:ok, %EpistemicRun{}}

      iex> EpistemicRunStorage.update_progress(run_id, :collecting, 50, %{agents_active: ["osint-1"]})
      {:ok, %EpistemicRun{}}
  """
  @spec update_progress(run_id(), EpistemicRun.phase(), integer(), map()) ::
          {:ok, EpistemicRun.t()} | {:error, :not_found | Ecto.Changeset.t()}
  @spec update_progress(term(), term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_progress(run_id, phase, completion_pct, extra_progress \\ %{}) do
    with {:ok, run} <- get(run_id) do
      run
      |> EpistemicRun.update_progress(phase, completion_pct, extra_progress)
      |> Repo.update()
      |> broadcast_update()
    end
  end

  @doc """
  Complete run successfully.

  ## Examples

      iex> EpistemicRunStorage.complete(run_id)
      {:ok, %EpistemicRun{status: :completed}}
  """
  @spec complete(run_id()) :: {:ok, EpistemicRun.t()} | {:error, :not_found | Ecto.Changeset.t()}
  def complete(run_id) do
    with {:ok, run} <- get(run_id) do
      run
      |> EpistemicRun.complete()
      |> Repo.update()
      |> broadcast_update()
    end
  end

  @doc """
  Fail run with error message.

  ## Examples

      iex> EpistemicRunStorage.fail(run_id, "Timeout error")
      {:ok, %EpistemicRun{status: :failed}}
  """
  @spec fail(run_id(), String.t()) ::
          {:ok, EpistemicRun.t()} | {:error, :not_found | Ecto.Changeset.t()}
  @spec fail(term(), term()) :: term()
  def fail(run_id, error_message) do
    with {:ok, run} <- get(run_id) do
      run
      |> EpistemicRun.fail(error_message)
      |> Repo.update()
      |> broadcast_update()
    end
  end

  @doc """
  Cancel run.

  ## Examples

      iex> EpistemicRunStorage.cancel(run_id)
      {:ok, %EpistemicRun{status: :cancelled}}
  """
  @spec cancel(run_id()) :: {:ok, EpistemicRun.t()} | {:error, :not_found | Ecto.Changeset.t()}
  def cancel(run_id) do
    with {:ok, run} <- get(run_id) do
      run
      |> EpistemicRun.cancel()
      |> Repo.update()
      |> broadcast_update()
    end
  end

  @doc """
  List runs for case with status filtering.

  ## Examples

      iex> EpistemicRunStorage.list_for_case(case_id)
      [%EpistemicRun{}, ...]

      iex> EpistemicRunStorage.list_for_case(case_id, status: :completed)
      [%EpistemicRun{}, ...]
  """
  @spec list_for_case(case_id(), keyword()) :: [EpistemicRun.t()]
  def list_for_case(case_id, opts \\ []) do
    import Ecto.Query

    query =
      from(r in EpistemicRun,
        where: r.case_id == ^case_id,
        order_by: [desc: r.inserted_at]
      )

    query =
      if status = Keyword.get(opts, :status) do
        where(query, [r], r.status == ^status)
      else
        query
      end

    query |> limit(1000) |> Repo.all()
  end

  @doc """
  Get active run for case (if any).

  ## Examples

      iex> EpistemicRunStorage.get_active_run(case_id)
      {:ok, %EpistemicRun{}}

      iex> EpistemicRunStorage.get_active_run(case_id)
      {:error, :no_active_run}
  """
  @spec get_active_run(case_id()) :: {:ok, EpistemicRun.t()} | {:error, :no_active_run}
  def get_active_run(case_id) do
    import Ecto.Query

    query =
      from(r in EpistemicRun,
        where:
          r.case_id == ^case_id and
            r.status in [
              :pending,
              :initializing,
              :collecting,
              :analyzing,
              :validating,
              :synthesizing
            ],
        order_by: [desc: r.inserted_at],
        limit: 1
      )

    case Repo.one(query) do
      nil -> {:error, :no_active_run}
      run -> {:ok, run}
    end
  end

  # Private Functions

  @spec broadcast_update({:ok, EpistemicRun.t()} | {:error, term()}) ::
          {:ok, EpistemicRun.t()} | {:error, term()}
  defp broadcast_update({:ok, run} = result) do
    # Broadcast real-time update via Phoenix PubSub
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "epistemic_run:#{run.id}",
      {:run_updated, run}
    )

    # Also broadcast to case subscribers
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "case:#{run.case_id}:runs",
      {:run_updated, run}
    )

    result
  end

  defp broadcast_update(error), do: error
end
