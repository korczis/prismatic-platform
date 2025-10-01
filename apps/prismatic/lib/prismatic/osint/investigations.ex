defmodule Prismatic.OSINT.Investigations do
  @moduledoc """
  Context for managing OSINT investigations.

  Provides functions for querying investigation results with preloaded associations.
  """

  import Ecto.Query
  alias Prismatic.Repo
  alias Prismatic.OSINT.Investigation
  alias Prismatic.OSINT.CzechLegal.{EnforcementProceeding, CourtCase, ISIRProceeding}

  @doc """
  Get investigation by ID with all results preloaded.

  ## Examples

      iex> get_investigation_with_results("inv-123")
      {:ok, %Investigation{enforcement_proceedings: [...], court_cases: [...]}}

      iex> get_investigation_with_results("nonexistent")
      {:error, :not_found}
  """
  def get_investigation_with_results(investigation_id) do
    case Repo.get(Investigation, investigation_id) do
      nil -> {:error, :not_found}
      investigation ->
        investigation = Repo.preload(investigation, [
          :enforcement_proceedings,
          :court_cases,
          :isir_proceedings
        ])
        {:ok, investigation}
    end
  end

  @doc """
  Get recent investigations for an entity.

  ## Examples

      iex> get_recent_investigations("12345678", 10)
      [%Investigation{}, ...]
  """
  def get_recent_investigations(entity_id, limit \\ 10) do
    Investigation
    |> where([i], fragment("? ->> 'entity_id' = ?", i.metadata, ^entity_id))
    |> order_by([i], desc: i.inserted_at)
    |> limit(^limit)
    |> Repo.all()
  end

  @doc """
  Check if entity has investigation in progress.

  ## Examples

      iex> investigation_in_progress?("12345678")
      {:ok, "existing-investigation-id"}

      iex> investigation_in_progress?("12345678")
      {:error, :none}
  """
  def investigation_in_progress?(entity_id) do
    query = from i in Investigation,
      where: fragment("? ->> 'entity_id' = ?", i.metadata, ^entity_id),
      where: i.status == "running",
      select: i.investigation_id

    case Repo.one(query) do
      nil -> {:error, :none}
      id -> {:ok, id}
    end
  end
end
