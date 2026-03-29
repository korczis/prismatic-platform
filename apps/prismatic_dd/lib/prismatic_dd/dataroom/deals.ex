defmodule PrismaticDd.Dataroom.Deals do
  @moduledoc """
  Deal lifecycle management for seller-side DD dataroom.

  Handles CRUD operations, phase transitions, and status changes
  for M&A deals. All mutations are audit-logged via Activity module.

  ## Phase Lifecycle

      preparation → dataroom_live → qa_active → negotiation → signing → closing

  Phase transitions are forward-only. Status can be changed independently.
  """

  import Ecto.Query

  alias PrismaticDd.Dataroom.Activity
  alias PrismaticDd.Dataroom.Telemetry
  alias PrismaticDd.Schemas.Deal

  require Logger

  @doc """
  Creates a new deal with audit logging.

  ## Examples

      iex> PrismaticDd.Dataroom.Deals.create_deal(%{name: "Project Alpha", code_name: "alpha"})
      {:ok, %Deal{}}

  """
  @spec create_deal(map(), keyword()) :: {:ok, Deal.t()} | {:error, Ecto.Changeset.t()}
  def create_deal(attrs, opts \\ []) do
    actor = Keyword.get(opts, :actor, "system")

    Telemetry.span(:deal_create, %{actor: actor}, fn ->
      %Deal{}
      |> Deal.changeset(attrs)
      |> repo().insert()
      |> case do
        {:ok, deal} ->
          Activity.log_event(deal.id, %{
            event_type: "deal_created",
            entity_type: "deal",
            entity_id: deal.id,
            actor: actor,
            details: %{name: deal.name, phase: deal.phase}
          })

          broadcast(deal.id, {:deal_created, deal})
          {:ok, deal}

        error ->
          error
      end
    end)
  end

  @doc """
  Gets a deal by ID.
  """
  @spec get_deal(Ecto.UUID.t()) :: Deal.t() | nil
  def get_deal(id) do
    repo().get(Deal, id)
  end

  @doc """
  Gets a deal by ID, raises if not found.
  """
  @spec get_deal!(Ecto.UUID.t()) :: Deal.t()
  def get_deal!(id) do
    repo().get!(Deal, id)
  end

  @doc """
  Lists deals with optional filters.
  """
  @spec list_deals(keyword()) :: [Deal.t()]
  def list_deals(opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)
    status = Keyword.get(opts, :status)
    phase = Keyword.get(opts, :phase)

    query =
      from(d in Deal,
        order_by: [desc: d.updated_at],
        limit: ^limit
      )

    query = if status, do: from(d in query, where: d.status == ^status), else: query
    query = if phase, do: from(d in query, where: d.phase == ^phase), else: query

    repo().all(query)
  end

  @doc """
  Updates a deal.
  """
  @spec update_deal(Deal.t(), map(), keyword()) :: {:ok, Deal.t()} | {:error, Ecto.Changeset.t()}
  def update_deal(%Deal{} = deal, attrs, opts \\ []) do
    actor = Keyword.get(opts, :actor, "system")

    deal
    |> Deal.changeset(attrs)
    |> repo().update()
    |> case do
      {:ok, updated_deal} ->
        Activity.log_event(updated_deal.id, %{
          event_type: "deal_status_changed",
          entity_type: "deal",
          entity_id: updated_deal.id,
          actor: actor,
          details: %{changes: attrs}
        })

        broadcast(updated_deal.id, {:deal_updated, updated_deal})
        {:ok, updated_deal}

      error ->
        error
    end
  end

  @doc """
  Advances the deal to the next phase.

  Returns error if the deal is already at the final phase (closing)
  or if the deal is not active.
  """
  @spec advance_phase(Deal.t(), keyword()) :: {:ok, Deal.t()} | {:error, atom()}
  def advance_phase(%Deal{status: status} = _deal, _opts) when status != "active" do
    {:error, :deal_not_active}
  end

  def advance_phase(%Deal{phase: phase} = deal, opts) do
    case Deal.next_phase(phase) do
      nil ->
        {:error, :already_at_final_phase}

      next_phase ->
        actor = Keyword.get(opts, :actor, "system")

        deal
        |> Deal.changeset(%{phase: next_phase})
        |> repo().update()
        |> case do
          {:ok, updated_deal} ->
            Activity.log_event(updated_deal.id, %{
              event_type: "deal_phase_changed",
              entity_type: "deal",
              entity_id: updated_deal.id,
              actor: actor,
              details: %{from_phase: phase, to_phase: next_phase}
            })

            broadcast(updated_deal.id, {:deal_phase_changed, updated_deal})
            {:ok, updated_deal}

          error ->
            error
        end
    end
  end

  @doc """
  Returns deal summary statistics.
  """
  @spec deal_stats(Ecto.UUID.t()) :: map()
  def deal_stats(deal_id) do
    doc_stats =
      repo().one(
        from(d in PrismaticDd.Schemas.DataroomDocument,
          where: d.deal_id == ^deal_id,
          select: %{
            total: count(d.id),
            approved: count(fragment("CASE WHEN ? = 'approved' THEN 1 END", d.status)),
            missing: count(fragment("CASE WHEN ? = 'missing' THEN 1 END", d.status))
          }
        )
      ) || %{total: 0, approved: 0, missing: 0}

    qa_stats =
      repo().one(
        from(q in PrismaticDd.Schemas.QAQuestion,
          where: q.deal_id == ^deal_id,
          select: %{
            total: count(q.id),
            pending: count(fragment("CASE WHEN ? IN ('new', 'in_progress') THEN 1 END", q.status)),
            answered: count(fragment("CASE WHEN ? IN ('approved', 'sent', 'closed') THEN 1 END", q.status))
          }
        )
      ) || %{total: 0, pending: 0, answered: 0}

    %{documents: doc_stats, questions: qa_stats}
  end

  defp repo, do: PrismaticDd.Repo.repo()

  defp broadcast(deal_id, message) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "dd:dataroom:#{deal_id}",
      message
    )
  rescue
    e in [ArgumentError] ->
      Logger.debug("[Dataroom.Deals] PubSub broadcast failed: #{Exception.message(e)}")
  end
end
