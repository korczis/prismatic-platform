defmodule PrismaticDd.Schemas.QAAnswerDraftTest do
  @moduledoc """
  Tests for QAAnswerDraft Ecto schema and approval state machine.
  TACH: Test coverage for apps/prismatic_dd/lib/prismatic_dd/schemas/qa_answer_draft.ex
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.QAAnswerDraft

  describe "approved?/1" do
    test "true when approved" do
      assert QAAnswerDraft.approved?(%QAAnswerDraft{approval_status: "approved"})
    end

    test "false when draft" do
      refute QAAnswerDraft.approved?(%QAAnswerDraft{approval_status: "draft"})
    end
  end

  describe "valid_transition?/2" do
    test "draft -> under_review" do
      assert QAAnswerDraft.valid_transition?("draft", "under_review")
    end

    test "draft -> approved is invalid" do
      refute QAAnswerDraft.valid_transition?("draft", "approved")
    end

    test "approved is terminal" do
      refute QAAnswerDraft.valid_transition?("approved", "draft")
    end
  end

  describe "changeset/2" do
    test "requires approved_by when approved" do
      cs =
        QAAnswerDraft.changeset(%QAAnswerDraft{}, %{
          answer_text: "A",
          question_id: Ecto.UUID.generate(),
          approval_status: "approved"
        })

      refute cs.valid?
    end
  end
end
