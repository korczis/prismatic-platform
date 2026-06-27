defmodule PrismaticDd.RE do
  @moduledoc """
  Context facade for the residential real-estate (RE) due-diligence domain.

  Wraps the `re_*` schemas with real CRUD operations, delegating persistence to
  the configured Ecto repo (`Prismatic.Repo` by default, overridable via the
  `:prismatic_dd, :repo` application env — same convention as
  `PrismaticDd.Repo`).

  Phase 1+2 exposes CRUD for `Project`, `BusinessPlanAssumption`, and
  `MarketObservation`; later phases (graph, scoring, board) extend this facade.
  """

  import Ecto.Query

  alias PrismaticDd.RE.Schemas.{BusinessPlanAssumption, MarketObservation, Project}

  @doc """
  Returns the underlying Ecto repo module.
  """
  @spec repo() :: module()
  def repo do
    Application.get_env(:prismatic_dd, :repo, Prismatic.Repo)
  end

  # -------------------------------------------------------
  # Project
  # -------------------------------------------------------

  @doc """
  Lists projects ordered by name.
  """
  @spec list_projects(keyword()) :: [Project.t()]
  def list_projects(opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    repo().all(
      from(p in Project,
        order_by: [asc: p.name],
        limit: ^limit,
        offset: ^offset
      )
    )
  end

  @doc """
  Gets a project by id, or `nil` if not found.
  """
  @spec get_project(Ecto.UUID.t()) :: Project.t() | nil
  def get_project(id), do: repo().get(Project, id)

  @doc """
  Creates a project from the given attributes.
  """
  @spec create_project(map()) :: {:ok, Project.t()} | {:error, Ecto.Changeset.t()}
  def create_project(attrs) do
    %Project{}
    |> Project.changeset(attrs)
    |> repo().insert()
  end

  @doc """
  Updates an existing project.
  """
  @spec update_project(Project.t(), map()) :: {:ok, Project.t()} | {:error, Ecto.Changeset.t()}
  def update_project(%Project{} = project, attrs) do
    project
    |> Project.changeset(attrs)
    |> repo().update()
  end

  @doc """
  Deletes a project.
  """
  @spec delete_project(Project.t()) :: {:ok, Project.t()} | {:error, Ecto.Changeset.t()}
  def delete_project(%Project{} = project), do: repo().delete(project)

  # -------------------------------------------------------
  # Business Plan Assumption
  # -------------------------------------------------------

  @doc """
  Lists assumptions for a given business plan version.
  """
  @spec list_assumptions(Ecto.UUID.t(), keyword()) :: [BusinessPlanAssumption.t()]
  def list_assumptions(business_plan_version_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 1000)

    repo().all(
      from(a in BusinessPlanAssumption,
        where: a.business_plan_version_id == ^business_plan_version_id,
        order_by: [asc: a.category, asc: a.label],
        limit: ^limit
      )
    )
  end

  @doc """
  Gets an assumption by id, or `nil` if not found.
  """
  @spec get_assumption(Ecto.UUID.t()) :: BusinessPlanAssumption.t() | nil
  def get_assumption(id), do: repo().get(BusinessPlanAssumption, id)

  @doc """
  Creates a BP assumption from the given attributes.
  """
  @spec create_assumption(map()) ::
          {:ok, BusinessPlanAssumption.t()} | {:error, Ecto.Changeset.t()}
  def create_assumption(attrs) do
    %BusinessPlanAssumption{}
    |> BusinessPlanAssumption.changeset(attrs)
    |> repo().insert()
  end

  @doc """
  Updates an existing BP assumption.
  """
  @spec update_assumption(BusinessPlanAssumption.t(), map()) ::
          {:ok, BusinessPlanAssumption.t()} | {:error, Ecto.Changeset.t()}
  def update_assumption(%BusinessPlanAssumption{} = assumption, attrs) do
    assumption
    |> BusinessPlanAssumption.changeset(attrs)
    |> repo().update()
  end

  @doc """
  Deletes a BP assumption.
  """
  @spec delete_assumption(BusinessPlanAssumption.t()) ::
          {:ok, BusinessPlanAssumption.t()} | {:error, Ecto.Changeset.t()}
  def delete_assumption(%BusinessPlanAssumption{} = assumption), do: repo().delete(assumption)

  # -------------------------------------------------------
  # Market Observation
  # -------------------------------------------------------

  @doc """
  Lists market observations, optionally filtered by `:price_kind` and `:segment`.
  """
  @spec list_market_observations(keyword()) :: [MarketObservation.t()]
  def list_market_observations(opts \\ []) do
    limit = Keyword.get(opts, :limit, 1000)
    price_kind = Keyword.get(opts, :price_kind)
    segment = Keyword.get(opts, :segment)

    query =
      from(o in MarketObservation,
        order_by: [desc: o.observed_at],
        limit: ^limit
      )

    query = if price_kind, do: from(o in query, where: o.price_kind == ^price_kind), else: query
    query = if segment, do: from(o in query, where: o.segment == ^segment), else: query

    repo().all(query)
  end

  @doc """
  Gets a market observation by id, or `nil` if not found.
  """
  @spec get_market_observation(Ecto.UUID.t()) :: MarketObservation.t() | nil
  def get_market_observation(id), do: repo().get(MarketObservation, id)

  @doc """
  Creates a market observation from the given attributes.
  """
  @spec create_market_observation(map()) ::
          {:ok, MarketObservation.t()} | {:error, Ecto.Changeset.t()}
  def create_market_observation(attrs) do
    %MarketObservation{}
    |> MarketObservation.changeset(attrs)
    |> repo().insert()
  end

  @doc """
  Updates an existing market observation.
  """
  @spec update_market_observation(MarketObservation.t(), map()) ::
          {:ok, MarketObservation.t()} | {:error, Ecto.Changeset.t()}
  def update_market_observation(%MarketObservation{} = observation, attrs) do
    observation
    |> MarketObservation.changeset(attrs)
    |> repo().update()
  end

  @doc """
  Deletes a market observation.
  """
  @spec delete_market_observation(MarketObservation.t()) ::
          {:ok, MarketObservation.t()} | {:error, Ecto.Changeset.t()}
  def delete_market_observation(%MarketObservation{} = observation), do: repo().delete(observation)
end
