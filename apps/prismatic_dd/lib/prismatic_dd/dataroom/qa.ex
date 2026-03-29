defmodule PrismaticDd.Dataroom.QA do
  @moduledoc """
  Q&A workflow for seller-side DD dataroom.

  Manages the lifecycle of buyer questions: intake, draft generation,
  evidence attachment, risk assessment, and explicit approval before
  any response is sendable.

  Human-in-the-loop is absolute. No answer draft becomes sendable
  without explicit approval by a named reviewer.
  """

  import Ecto.Query

  alias PrismaticDd.Dataroom.Activity
  alias PrismaticDd.Dataroom.Telemetry
  alias PrismaticDd.Schemas.QAAnswerDraft
  alias PrismaticDd.Schemas.QAQuestion

  require Logger

  # -----------------------------------------------------------
  # Questions
  # -----------------------------------------------------------

  @doc """
  Receives a new question into the Q&A queue.

  Automatically assigns the next question number for the deal.
  """
  @spec receive_question(map(), keyword()) :: {:ok, QAQuestion.t()} | {:error, Ecto.Changeset.t()}
  def receive_question(attrs, opts \\ []) do
    actor = Keyword.get(opts, :actor, "system")
    deal_id = Map.get(attrs, :deal_id) || Map.get(attrs, "deal_id")

    Telemetry.span(:question_receive, %{deal_id: deal_id}, fn ->
      next_number = next_question_number(deal_id)
      attrs = Map.put(attrs, :question_number, next_number)

      %QAQuestion{}
      |> QAQuestion.changeset(attrs)
      |> repo().insert()
      |> case do
        {:ok, question} ->
          Activity.log_event(deal_id, %{
            event_type: "question_received",
            entity_type: "question",
            entity_id: question.id,
            actor: actor,
            details: %{
              question_number: question.question_number,
              category: question.category,
              priority: question.priority,
              source: question.source
            }
          })

          broadcast(deal_id, {:question_received, question})
          {:ok, question}

        error ->
          error
      end
    end)
  end

  @doc """
  Gets a question by ID with preloaded answer drafts.
  """
  @spec get_question(Ecto.UUID.t()) :: QAQuestion.t() | nil
  def get_question(id) do
    repo().one(
      from(q in QAQuestion,
        where: q.id == ^id,
        preload: [answer_drafts: ^from(a in QAAnswerDraft, order_by: [desc: a.version])]
      )
    )
  end

  @doc """
  Lists questions for a deal with optional filters.
  """
  @spec list_questions(Ecto.UUID.t(), keyword()) :: [QAQuestion.t()]
  def list_questions(deal_id, opts \\ []) do
    status = Keyword.get(opts, :status)
    category = Keyword.get(opts, :category)
    limit = Keyword.get(opts, :limit, 200)

    query =
      from(q in QAQuestion,
        where: q.deal_id == ^deal_id,
        order_by: [asc: q.question_number],
        limit: ^limit
      )

    query = if status, do: from(q in query, where: q.status == ^status), else: query
    query = if category, do: from(q in query, where: q.category == ^category), else: query

    repo().all(query)
  end

  @doc """
  Updates a question (assignment, status, etc.).
  """
  @spec update_question(QAQuestion.t(), map(), keyword()) ::
          {:ok, QAQuestion.t()} | {:error, Ecto.Changeset.t()}
  def update_question(%QAQuestion{} = question, attrs, opts \\ []) do
    actor = Keyword.get(opts, :actor, "system")

    question
    |> QAQuestion.changeset(attrs)
    |> repo().update()
    |> case do
      {:ok, updated} ->
        event_type =
          cond do
            Map.has_key?(attrs, :assigned_to) || Map.has_key?(attrs, "assigned_to") ->
              "question_assigned"

            Map.has_key?(attrs, :status) || Map.has_key?(attrs, "status") ->
              "question_status_changed"

            true ->
              "question_status_changed"
          end

        Activity.log_event(question.deal_id, %{
          event_type: event_type,
          entity_type: "question",
          entity_id: question.id,
          actor: actor,
          details: %{changes: attrs}
        })

        broadcast(question.deal_id, {:question_updated, updated})
        {:ok, updated}

      error ->
        error
    end
  end

  # -----------------------------------------------------------
  # Answer Drafts
  # -----------------------------------------------------------

  @doc """
  Creates a new answer draft for a question.

  The draft starts in `draft` status and must go through
  approval before it can be sent.
  """
  @spec create_draft(map(), keyword()) :: {:ok, QAAnswerDraft.t()} | {:error, Ecto.Changeset.t()}
  def create_draft(attrs, opts \\ []) do
    actor = Keyword.get(opts, :actor, "system")
    question_id = Map.get(attrs, :question_id) || Map.get(attrs, "question_id")

    Telemetry.span(:draft_create, %{question_id: question_id}, fn ->
      next_version = next_draft_version(question_id)
      attrs = Map.put(attrs, :version, next_version)

      %QAAnswerDraft{}
      |> QAAnswerDraft.changeset(attrs)
      |> repo().insert()
      |> case do
        {:ok, draft} ->
          question = repo().get(QAQuestion, question_id)

          if question do
            Activity.log_event(question.deal_id, %{
              event_type: "draft_created",
              entity_type: "answer_draft",
              entity_id: draft.id,
              actor: actor,
              details: %{question_id: question_id, version: draft.version}
            })

            # Auto-advance question status to draft_ready
            if question.status in ~w(new in_progress) do
              update_question(question, %{status: "draft_ready"}, actor: "system")
            end
          end

          {:ok, draft}

        error ->
          error
      end
    end)
  end

  @doc """
  Gets a draft by ID.
  """
  @spec get_draft(Ecto.UUID.t()) :: QAAnswerDraft.t() | nil
  def get_draft(id) do
    repo().get(QAAnswerDraft, id)
  end

  @doc """
  Submits a draft for review.

  Transitions: draft → under_review
  """
  @spec submit_for_review(QAAnswerDraft.t(), keyword()) ::
          {:ok, QAAnswerDraft.t()} | {:error, atom() | Ecto.Changeset.t()}
  def submit_for_review(%QAAnswerDraft{} = draft, opts \\ []) do
    transition_draft(draft, "under_review", opts)
  end

  @doc """
  Approves a draft. Requires an actor (the approver).

  Transitions: under_review → approved
  """
  @spec approve_draft(QAAnswerDraft.t(), keyword()) ::
          {:ok, QAAnswerDraft.t()} | {:error, atom() | Ecto.Changeset.t()}
  def approve_draft(%QAAnswerDraft{} = draft, opts) do
    actor = Keyword.get(opts, :actor)

    if is_nil(actor) || actor == "" do
      {:error, :approver_required}
    else
      transition_draft(
        draft,
        "approved",
        Keyword.put(opts, :extra_attrs, %{
          approved_by: actor,
          approved_at: DateTime.utc_now()
        })
      )
    end
  end

  @doc """
  Rejects a draft with a reason.

  Transitions: under_review → rejected
  """
  @spec reject_draft(QAAnswerDraft.t(), String.t(), keyword()) ::
          {:ok, QAAnswerDraft.t()} | {:error, atom() | Ecto.Changeset.t()}
  def reject_draft(%QAAnswerDraft{} = draft, reason, opts \\ []) do
    transition_draft(
      draft,
      "rejected",
      Keyword.put(opts, :extra_attrs, %{
        rejection_reason: reason
      })
    )
  end

  @doc """
  Requests revision on a draft.

  Transitions: under_review → revision_requested
  """
  @spec request_revision(QAAnswerDraft.t(), String.t(), keyword()) ::
          {:ok, QAAnswerDraft.t()} | {:error, atom() | Ecto.Changeset.t()}
  def request_revision(%QAAnswerDraft{} = draft, reason, opts \\ []) do
    transition_draft(
      draft,
      "revision_requested",
      Keyword.put(opts, :extra_attrs, %{
        rejection_reason: reason
      })
    )
  end

  @doc """
  Returns a draft to draft status for revision.

  Transitions: rejected/revision_requested → draft
  """
  @spec revise_draft(QAAnswerDraft.t(), keyword()) ::
          {:ok, QAAnswerDraft.t()} | {:error, atom() | Ecto.Changeset.t()}
  def revise_draft(%QAAnswerDraft{} = draft, opts \\ []) do
    transition_draft(draft, "draft", opts)
  end

  # -----------------------------------------------------------
  # Private helpers
  # -----------------------------------------------------------

  defp transition_draft(%QAAnswerDraft{} = draft, target_status, opts) do
    actor = Keyword.get(opts, :actor, "system")
    extra_attrs = Keyword.get(opts, :extra_attrs, %{})

    if QAAnswerDraft.valid_transition?(draft.approval_status, target_status) do
      attrs = Map.merge(%{approval_status: target_status}, extra_attrs)

      draft
      |> QAAnswerDraft.changeset(attrs)
      |> repo().update()
      |> case do
        {:ok, updated_draft} ->
          question = repo().get(QAQuestion, draft.question_id)

          if question do
            event_type =
              case target_status do
                "under_review" -> "draft_submitted_for_review"
                "approved" -> "draft_approved"
                "rejected" -> "draft_rejected"
                "revision_requested" -> "draft_revision_requested"
                _ -> "draft_updated"
              end

            Activity.log_event(question.deal_id, %{
              event_type: event_type,
              entity_type: "answer_draft",
              entity_id: draft.id,
              actor: actor,
              details: %{
                from_status: draft.approval_status,
                to_status: target_status,
                question_id: draft.question_id
              }
            })

            # Update question status based on draft status
            new_q_status =
              case target_status do
                "under_review" -> "under_review"
                "approved" -> "approved"
                _ -> nil
              end

            if new_q_status do
              update_question(question, %{status: new_q_status}, actor: actor)
            end
          end

          {:ok, updated_draft}

        error ->
          error
      end
    else
      {:error, :invalid_transition}
    end
  end

  defp next_question_number(deal_id) do
    result =
      repo().one(
        from(q in QAQuestion,
          where: q.deal_id == ^deal_id,
          select: max(q.question_number)
        )
      )

    (result || 0) + 1
  end

  defp next_draft_version(question_id) do
    result =
      repo().one(
        from(a in QAAnswerDraft,
          where: a.question_id == ^question_id,
          select: max(a.version)
        )
      )

    (result || 0) + 1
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
      Logger.debug("[Dataroom.QA] PubSub broadcast failed: #{Exception.message(e)}")
  end
end
