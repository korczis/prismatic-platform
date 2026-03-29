defmodule PrismaticDd.Dataroom do
  @moduledoc """
  Seller-side DD dataroom facade.

  Provides the primary public API for the dataroom subsystem.
  Coordinates deals, documents, Q&A, checklist computation,
  activity logging, and role-based access control.

  ## Architecture

  All operations are backed by PostgreSQL via `Prismatic.Repo`.
  Real-time updates are broadcast via PubSub on `dd:dataroom:{deal_id}`.
  Telemetry events are emitted for all significant operations.

  ## Human-in-the-Loop

  No answer draft can be sent without explicit approval by a named
  reviewer. This is enforced at the domain level, not just the UI.

  ## Modules

  - `Deals` - Deal lifecycle management
  - `Documents` - Document registration, status, versioning
  - `QA` - Question intake, draft generation, approval workflow
  - `Checklist` - Completion metrics and standard templates
  - `Activity` - Immutable audit trail
  - `Roles` - Permission model
  - `Telemetry` - Instrumentation
  """

  alias PrismaticDd.Dataroom.Checklist
  alias PrismaticDd.Dataroom.Deals
  alias PrismaticDd.Dataroom.Documents
  alias PrismaticDd.Dataroom.QA
  alias PrismaticDd.Dataroom.Roles

  # -----------------------------------------------------------
  # Deals
  # -----------------------------------------------------------

  @doc """
  Creates a new deal.
  """
  @spec create_deal(map(), keyword()) :: {:ok, term()} | {:error, term()}
  defdelegate create_deal(attrs, opts \\ []), to: Deals

  @doc """
  Gets a deal by ID.
  """
  @spec get_deal(Ecto.UUID.t()) :: term() | nil
  defdelegate get_deal(id), to: Deals

  @doc """
  Lists deals with filters.
  """
  @spec list_deals(keyword()) :: [term()]
  defdelegate list_deals(opts \\ []), to: Deals

  @doc """
  Updates a deal.
  """
  @spec update_deal(term(), map(), keyword()) :: {:ok, term()} | {:error, term()}
  defdelegate update_deal(deal, attrs, opts \\ []), to: Deals

  @doc """
  Advances deal to next phase.
  """
  @spec advance_phase(term(), keyword()) :: {:ok, term()} | {:error, term()}
  defdelegate advance_phase(deal, opts), to: Deals

  @doc """
  Returns deal summary statistics.
  """
  @spec deal_stats(Ecto.UUID.t()) :: map()
  defdelegate deal_stats(deal_id), to: Deals

  # -----------------------------------------------------------
  # Documents
  # -----------------------------------------------------------

  @doc """
  Registers a document in the dataroom.
  """
  @spec register_document(map(), keyword()) :: {:ok, term()} | {:error, term()}
  defdelegate register_document(attrs, opts \\ []), to: Documents

  @doc """
  Gets a document by ID.
  """
  @spec get_document(Ecto.UUID.t()) :: term() | nil
  defdelegate get_document(id), to: Documents

  @doc """
  Lists documents for a deal.
  """
  @spec list_documents(Ecto.UUID.t(), keyword()) :: [term()]
  defdelegate list_documents(deal_id, opts \\ []), to: Documents

  @doc """
  Updates a document.
  """
  @spec update_document(term(), map(), keyword()) :: {:ok, term()} | {:error, term()}
  defdelegate update_document(doc, attrs, opts \\ []), to: Documents

  @doc """
  Changes a document's status.
  """
  @spec change_document_status(term(), String.t(), keyword()) :: {:ok, term()} | {:error, term()}
  defdelegate change_document_status(doc, status, opts \\ []), to: Documents, as: :change_status

  @doc """
  Bulk-registers documents from a checklist template.
  """
  @spec register_checklist(Ecto.UUID.t(), [map()], keyword()) :: {:ok, [term()]} | {:error, term()}
  defdelegate register_checklist(deal_id, docs, opts \\ []), to: Documents

  @doc """
  Returns documents grouped by category.
  """
  @spec documents_by_category(Ecto.UUID.t()) :: map()
  defdelegate documents_by_category(deal_id), to: Documents

  @doc """
  Returns overdue documents.
  """
  @spec overdue_documents(Ecto.UUID.t()) :: [term()]
  defdelegate overdue_documents(deal_id), to: Documents

  # -----------------------------------------------------------
  # Q&A
  # -----------------------------------------------------------

  @doc """
  Receives a new question.
  """
  @spec receive_question(map(), keyword()) :: {:ok, term()} | {:error, term()}
  defdelegate receive_question(attrs, opts \\ []), to: QA

  @doc """
  Gets a question with answer drafts.
  """
  @spec get_question(Ecto.UUID.t()) :: term() | nil
  defdelegate get_question(id), to: QA

  @doc """
  Lists questions for a deal.
  """
  @spec list_questions(Ecto.UUID.t(), keyword()) :: [term()]
  defdelegate list_questions(deal_id, opts \\ []), to: QA

  @doc """
  Updates a question.
  """
  @spec update_question(term(), map(), keyword()) :: {:ok, term()} | {:error, term()}
  defdelegate update_question(question, attrs, opts \\ []), to: QA

  @doc """
  Creates an answer draft.
  """
  @spec create_draft(map(), keyword()) :: {:ok, term()} | {:error, term()}
  defdelegate create_draft(attrs, opts \\ []), to: QA

  @doc """
  Gets a draft by ID.
  """
  @spec get_draft(Ecto.UUID.t()) :: term() | nil
  defdelegate get_draft(id), to: QA

  @doc """
  Submits a draft for review.
  """
  @spec submit_for_review(term(), keyword()) :: {:ok, term()} | {:error, term()}
  defdelegate submit_for_review(draft, opts \\ []), to: QA

  @doc """
  Approves a draft.
  """
  @spec approve_draft(term(), keyword()) :: {:ok, term()} | {:error, term()}
  defdelegate approve_draft(draft, opts), to: QA

  @doc """
  Rejects a draft.
  """
  @spec reject_draft(term(), String.t(), keyword()) :: {:ok, term()} | {:error, term()}
  defdelegate reject_draft(draft, reason, opts \\ []), to: QA

  @doc """
  Requests revision on a draft.
  """
  @spec request_revision(term(), String.t(), keyword()) :: {:ok, term()} | {:error, term()}
  defdelegate request_revision(draft, reason, opts \\ []), to: QA

  # -----------------------------------------------------------
  # Checklist
  # -----------------------------------------------------------

  @doc """
  Completion metrics by category.
  """
  @spec completion_by_category(Ecto.UUID.t()) :: map()
  defdelegate completion_by_category(deal_id), to: Checklist

  @doc """
  Overall completion metrics.
  """
  @spec overall_completion(Ecto.UUID.t()) :: map()
  defdelegate overall_completion(deal_id), to: Checklist

  @doc """
  Returns the standard M&A checklist template.
  """
  @spec standard_checklist() :: [map()]
  defdelegate standard_checklist(), to: Checklist

  # -----------------------------------------------------------
  # Roles
  # -----------------------------------------------------------

  @doc """
  Checks role authorization for an action.
  """
  @spec authorized?(String.t(), String.t()) :: boolean()
  defdelegate authorized?(role, action), to: Roles

  @doc """
  Guards an action by role.
  """
  @spec guard(String.t(), String.t()) :: :ok | {:error, :unauthorized}
  defdelegate guard(role, action), to: Roles

  # -----------------------------------------------------------
  # Convenience: Setup deal with standard checklist
  # -----------------------------------------------------------

  @doc """
  Creates a deal and populates it with the standard M&A checklist.

  This is the typical entry point for setting up a new dataroom.

  ## Examples

      {:ok, deal, docs} = PrismaticDd.Dataroom.setup_deal(%{
        name: "Project Phoenix",
        code_name: "phoenix",
        target_entity_name: "Acme Corp s.r.o."
      }, actor: "korczis")

  """
  @spec setup_deal(map(), keyword()) :: {:ok, term(), [term()]} | {:error, term()}
  def setup_deal(attrs, opts \\ []) do
    case create_deal(attrs, opts) do
      {:ok, deal} ->
        checklist = standard_checklist()

        case register_checklist(deal.id, checklist, opts) do
          {:ok, docs} -> {:ok, deal, docs}
          {:error, reason} -> {:error, {:checklist_failed, reason}}
        end

      error ->
        error
    end
  end
end
