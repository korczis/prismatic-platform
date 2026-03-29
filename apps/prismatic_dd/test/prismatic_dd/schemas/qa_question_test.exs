defmodule PrismaticDd.Schemas.QAQuestionTest do
  @moduledoc """
  Tests for QAQuestion Ecto schema.
  TACH: Test coverage for apps/prismatic_dd/lib/prismatic_dd/schemas/qa_question.ex
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.QAQuestion

  describe "needs_attention?/1" do
    test "true for new questions" do
      assert QAQuestion.needs_attention?(%QAQuestion{status: "new"})
    end

    test "false for sent" do
      refute QAQuestion.needs_attention?(%QAQuestion{status: "sent"})
    end
  end

  describe "changeset/2" do
    test "requires question_text, category, deal_id" do
      changeset = QAQuestion.changeset(%QAQuestion{}, %{})
      refute changeset.valid?
    end

    test "validates priority" do
      cs =
        QAQuestion.changeset(%QAQuestion{}, %{
          question_text: "Q",
          category: "legal",
          deal_id: Ecto.UUID.generate(),
          priority: "bad"
        })

      refute cs.valid?
    end
  end
end
