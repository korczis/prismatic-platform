defmodule PrismaticDd.Dataroom.Activity do
  @moduledoc """
  Activity event logging for DD dataroom audit trail.

  Provides immutable event logging and querying for all dataroom
  actions. Events are append-only and never modified after creation.
  """

  import Ecto.Query

  alias PrismaticDd.Schemas.DdActivityEvent

  @doc """
  Logs an activity event.

  ## Examples

      iex> PrismaticDd.Dataroom.Activity.log_event(deal_id, %{
      ...>   event_type: "document_registered",
      ...>   entity_type: "document",
      ...>   entity_id: doc_id,
      ...>   actor: "korczis",
      ...>   details: %{title: "Articles of Association"}
      ...> })
      {:ok, %DdActivityEvent{}}

  """
  @spec log_event(Ecto.UUID.t(), map()) :: {:ok, DdActivityEvent.t()} | {:error, Ecto.Changeset.t()}
  def log_event(deal_id, attrs) do
    attrs = Map.put(attrs, :deal_id, deal_id)

    %DdActivityEvent{}
    |> DdActivityEvent.changeset(attrs)
    |> repo().insert()
  end

  @doc """
  Lists activity events for a deal, most recent first.
  """
  @spec list_events(Ecto.UUID.t(), keyword()) :: [DdActivityEvent.t()]
  def list_events(deal_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    event_type = Keyword.get(opts, :event_type)
    entity_type = Keyword.get(opts, :entity_type)

    query =
      from(e in DdActivityEvent,
        where: e.deal_id == ^deal_id,
        order_by: [desc: e.inserted_at],
        limit: ^limit
      )

    query = if event_type, do: from(e in query, where: e.event_type == ^event_type), else: query

    query =
      if entity_type, do: from(e in query, where: e.entity_type == ^entity_type), else: query

    repo().all(query)
  end

  @doc """
  Counts events by type for a deal.
  """
  @spec event_counts(Ecto.UUID.t()) :: %{String.t() => non_neg_integer()}
  def event_counts(deal_id) do
    from(e in DdActivityEvent,
      where: e.deal_id == ^deal_id,
      group_by: e.event_type,
      select: {e.event_type, count(e.id)}
    )
    |> repo().all()
    |> Map.new()
  end

  defp repo, do: PrismaticDd.Repo.repo()
end
