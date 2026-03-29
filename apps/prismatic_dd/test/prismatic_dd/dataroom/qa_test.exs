defmodule PrismaticDd.Dataroom.QATest do
  @moduledoc """
  Tests for DD Dataroom Q&A workflow including approval state machine.
  """

  use ExUnit.Case, async: false

  alias PrismaticDd.Schemas.QAAnswerDraft
  alias PrismaticDd.Schemas.QAQuestion

  describe "QAQuestion schema" do
    test "statuses/0 returns all statuses" do
      statuses = QAQuestion.statuses()
      assert "new" in statuses
      assert "approved" in statuses
      assert "sent" in statuses
      assert "closed" in statuses
    end

    test "priorities/0 returns all priorities" do
      priorities = QAQuestion.priorities()
      assert priorities == ~w(low medium high critical)
    end

    test "needs_attention?/1 returns true for active statuses" do
      assert QAQuestion.needs_attention?(%QAQuestion{status: "new"})
      assert QAQuestion.needs_attention?(%QAQuestion{status: "in_progress"})
      assert QAQuestion.needs_attention?(%QAQuestion{status: "draft_ready"})
      assert QAQuestion.needs_attention?(%QAQuestion{status: "under_review"})
    end

    test "needs_attention?/1 returns false for terminal statuses" do
      refute QAQuestion.needs_attention?(%QAQuestion{status: "approved"})
      refute QAQuestion.needs_attention?(%QAQuestion{status: "sent"})
      refute QAQuestion.needs_attention?(%QAQuestion{status: "closed"})
    end

    test "changeset validates required fields" do
      changeset = QAQuestion.changeset(%QAQuestion{}, %{})
      refute changeset.valid?
      errors = errors_on(changeset)
      assert errors[:question_text]
      assert errors[:category]
      assert errors[:deal_id]
    end

    test "changeset validates priority" do
      changeset =
        QAQuestion.changeset(%QAQuestion{}, %{
          question_text: "Test",
          category: "legal",
          deal_id: Ecto.UUID.generate(),
          priority: "invalid"
        })

      assert %{priority: ["is invalid"]} = errors_on(changeset)
    end

    test "changeset validates source" do
      changeset =
        QAQuestion.changeset(%QAQuestion{}, %{
          question_text: "Test",
          category: "legal",
          deal_id: Ecto.UUID.generate(),
          source: "invalid"
        })

      assert %{source: ["is invalid"]} = errors_on(changeset)
    end

    test "changeset accepts valid question" do
      changeset =
        QAQuestion.changeset(%QAQuestion{}, %{
          question_text: "Please provide audited financials for FY2025",
          category: "financial",
          deal_id: Ecto.UUID.generate(),
          priority: "high",
          source: "email",
          assigned_to: "CFO"
        })

      assert changeset.valid?
    end
  end

  describe "QAAnswerDraft schema" do
    test "approval_statuses/0 returns all statuses" do
      statuses = QAAnswerDraft.approval_statuses()
      assert "draft" in statuses
      assert "approved" in statuses
      assert "rejected" in statuses
    end

    test "approved?/1 works correctly" do
      assert QAAnswerDraft.approved?(%QAAnswerDraft{approval_status: "approved"})
      refute QAAnswerDraft.approved?(%QAAnswerDraft{approval_status: "draft"})
      refute QAAnswerDraft.approved?(%QAAnswerDraft{approval_status: "under_review"})
      refute QAAnswerDraft.approved?(%QAAnswerDraft{approval_status: "rejected"})
    end

    test "changeset requires approved_by when status is approved" do
      changeset =
        QAAnswerDraft.changeset(%QAAnswerDraft{}, %{
          answer_text: "Here are the financials...",
          question_id: Ecto.UUID.generate(),
          approval_status: "approved"
        })

      refute changeset.valid?
      assert %{approved_by: _} = errors_on(changeset)
    end

    test "changeset accepts approved with approved_by" do
      changeset =
        QAAnswerDraft.changeset(%QAAnswerDraft{}, %{
          answer_text: "Here are the financials...",
          question_id: Ecto.UUID.generate(),
          approval_status: "approved",
          approved_by: "CFO"
        })

      assert changeset.valid?
    end
  end

  describe "approval state transitions" do
    test "draft -> under_review is valid" do
      assert QAAnswerDraft.valid_transition?("draft", "under_review")
    end

    test "under_review -> approved is valid" do
      assert QAAnswerDraft.valid_transition?("under_review", "approved")
    end

    test "under_review -> rejected is valid" do
      assert QAAnswerDraft.valid_transition?("under_review", "rejected")
    end

    test "under_review -> revision_requested is valid" do
      assert QAAnswerDraft.valid_transition?("under_review", "revision_requested")
    end

    test "rejected -> draft is valid (re-edit)" do
      assert QAAnswerDraft.valid_transition?("rejected", "draft")
    end

    test "revision_requested -> draft is valid (re-edit)" do
      assert QAAnswerDraft.valid_transition?("revision_requested", "draft")
    end

    test "draft -> approved is INVALID (must go through review)" do
      refute QAAnswerDraft.valid_transition?("draft", "approved")
    end

    test "approved -> draft is INVALID (terminal state)" do
      refute QAAnswerDraft.valid_transition?("approved", "draft")
    end

    test "approved -> rejected is INVALID" do
      refute QAAnswerDraft.valid_transition?("approved", "rejected")
    end

    test "draft -> rejected is INVALID (must be under_review first)" do
      refute QAAnswerDraft.valid_transition?("draft", "rejected")
    end

    test "rejected -> approved is INVALID (must go back to draft first)" do
      refute QAAnswerDraft.valid_transition?("rejected", "approved")
    end

    test "invalid from state returns false" do
      refute QAAnswerDraft.valid_transition?("nonexistent", "draft")
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
