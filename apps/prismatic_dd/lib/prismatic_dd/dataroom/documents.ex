defmodule PrismaticDd.Dataroom.Documents do
  @moduledoc """
  Document management for seller-side DD dataroom.

  Handles document registration, status tracking, versioning,
  and category-based organization for M&A dataroom checklists.
  """

  import Ecto.Query

  alias PrismaticDd.Dataroom.Activity
  alias PrismaticDd.Dataroom.Telemetry
  alias PrismaticDd.Schemas.DataroomDocument

  require Logger

  @doc """
  Registers a new document in the dataroom.
  """
  @spec register_document(map(), keyword()) :: {:ok, DataroomDocument.t()} | {:error, Ecto.Changeset.t()}
  def register_document(attrs, opts \\ []) do
    actor = Keyword.get(opts, :actor, "system")

    Telemetry.span(:document_register, %{category: Map.get(attrs, :category, "unknown")}, fn ->
      %DataroomDocument{}
      |> DataroomDocument.changeset(attrs)
      |> repo().insert()
      |> case do
        {:ok, doc} ->
          deal_id = Map.get(attrs, :deal_id) || Map.get(attrs, "deal_id")

          Activity.log_event(deal_id, %{
            event_type: "document_registered",
            entity_type: "document",
            entity_id: doc.id,
            actor: actor,
            details: %{title: doc.title, category: doc.category, status: doc.status}
          })

          broadcast(deal_id, {:document_registered, doc})
          {:ok, doc}

        error ->
          error
      end
    end)
  end

  @doc """
  Gets a document by ID.
  """
  @spec get_document(Ecto.UUID.t()) :: DataroomDocument.t() | nil
  def get_document(id) do
    repo().get(DataroomDocument, id)
  end

  @doc """
  Lists documents for a deal, optionally filtered by category or status.
  """
  @spec list_documents(Ecto.UUID.t(), keyword()) :: [DataroomDocument.t()]
  def list_documents(deal_id, opts \\ []) do
    category = Keyword.get(opts, :category)
    status = Keyword.get(opts, :status)
    limit = Keyword.get(opts, :limit, 500)

    query =
      from(d in DataroomDocument,
        where: d.deal_id == ^deal_id,
        order_by: [asc: d.category, asc: d.title],
        limit: ^limit
      )

    query = if category, do: from(d in query, where: d.category == ^category), else: query
    query = if status, do: from(d in query, where: d.status == ^status), else: query

    repo().all(query)
  end

  @doc """
  Updates a document's fields.
  """
  @spec update_document(DataroomDocument.t(), map(), keyword()) ::
          {:ok, DataroomDocument.t()} | {:error, Ecto.Changeset.t()}
  def update_document(%DataroomDocument{} = doc, attrs, opts \\ []) do
    actor = Keyword.get(opts, :actor, "system")

    doc
    |> DataroomDocument.changeset(attrs)
    |> repo().update()
    |> case do
      {:ok, updated_doc} ->
        Activity.log_event(doc.deal_id, %{
          event_type: "document_updated",
          entity_type: "document",
          entity_id: doc.id,
          actor: actor,
          details: %{changes: attrs}
        })

        broadcast(doc.deal_id, {:document_updated, updated_doc})
        {:ok, updated_doc}

      error ->
        error
    end
  end

  @doc """
  Changes a document's status with validation and audit logging.
  """
  @spec change_status(DataroomDocument.t(), String.t(), keyword()) ::
          {:ok, DataroomDocument.t()} | {:error, Ecto.Changeset.t()}
  def change_status(%DataroomDocument{} = doc, new_status, opts \\ []) do
    actor = Keyword.get(opts, :actor, "system")
    old_status = doc.status

    doc
    |> DataroomDocument.changeset(%{status: new_status})
    |> repo().update()
    |> case do
      {:ok, updated_doc} ->
        Activity.log_event(doc.deal_id, %{
          event_type: "document_status_changed",
          entity_type: "document",
          entity_id: doc.id,
          actor: actor,
          details: %{from_status: old_status, to_status: new_status}
        })

        broadcast(doc.deal_id, {:document_status_changed, updated_doc})
        {:ok, updated_doc}

      error ->
        error
    end
  end

  @doc """
  Bulk-registers documents from a checklist template.

  Accepts a list of document attribute maps and inserts them all
  for the given deal.
  """
  @spec register_checklist(Ecto.UUID.t(), [map()], keyword()) ::
          {:ok, [DataroomDocument.t()]} | {:error, term()}
  def register_checklist(deal_id, document_list, opts \\ []) do
    actor = Keyword.get(opts, :actor, "system")

    results =
      Enum.map(document_list, fn doc_attrs ->
        attrs = Map.put(doc_attrs, :deal_id, deal_id)

        case register_document(attrs, actor: actor) do
          {:ok, doc} -> {:ok, doc}
          {:error, _} = err -> err
        end
      end)

    errors = Enum.filter(results, &match?({:error, _}, &1))

    if errors == [] do
      docs = Enum.map(results, fn {:ok, doc} -> doc end)
      {:ok, docs}
    else
      {:error, {:partial_failure, length(errors), results}}
    end
  end

  @doc """
  Returns documents grouped by category for a deal.
  """
  @spec documents_by_category(Ecto.UUID.t()) :: %{String.t() => [DataroomDocument.t()]}
  def documents_by_category(deal_id) do
    deal_id
    |> list_documents()
    |> Enum.group_by(& &1.category)
  end

  @doc """
  Returns documents that are overdue (past deadline and not approved).
  """
  @spec overdue_documents(Ecto.UUID.t()) :: [DataroomDocument.t()]
  def overdue_documents(deal_id) do
    today = Date.utc_today()

    repo().all(
      from(d in DataroomDocument,
        where:
          d.deal_id == ^deal_id and
            not is_nil(d.deadline) and
            d.deadline < ^today and
            d.status not in ^~w(approved uploaded),
        order_by: [asc: d.deadline],
        limit: 200
      )
    )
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
      Logger.debug("[Dataroom.Documents] PubSub broadcast failed: #{Exception.message(e)}")
  end
end
