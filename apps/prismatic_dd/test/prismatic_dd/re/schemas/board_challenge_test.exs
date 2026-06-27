defmodule PrismaticDd.RE.Schemas.BoardChallengeTest do
  @moduledoc """
  Changeset + schema-shape tests for `PrismaticDd.RE.Schemas.BoardChallenge`.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Schemas.BoardChallenge

  describe "changeset/2 — validity" do
    test "valid with required persona + question" do
      cs =
        BoardChallenge.changeset(%BoardChallenge{}, %{
          persona: :cfo,
          question: "Where does the 10 u/mo velocity come from?",
          objection: "BP velocity exceeds observed market.",
          approval_blocker: true
        })

      assert cs.valid?
    end

    test "missing required fields ⇒ invalid" do
      cs = BoardChallenge.changeset(%BoardChallenge{}, %{})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :persona)
      assert Keyword.has_key?(cs.errors, :question)
    end

    test "empty question ⇒ invalid (min length 1)" do
      cs = BoardChallenge.changeset(%BoardChallenge{}, %{persona: :ceo, question: ""})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :question)
    end

    test "unknown persona ⇒ invalid" do
      cs = BoardChallenge.changeset(%BoardChallenge{}, %{persona: :intern, question: "?"})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :persona)
    end

    test "approval_blocker defaults to false" do
      assert %BoardChallenge{}.approval_blocker == false
    end
  end

  describe "introspection" do
    test "personas/0 includes the documented board roles" do
      personas = BoardChallenge.personas()
      assert :ceo in personas
      assert :cfo in personas
      assert :credit_committee in personas
      assert :auditor in personas
    end

    test "__schema__ source + fields" do
      assert BoardChallenge.__schema__(:source) == "re_board_challenges"
      fields = BoardChallenge.__schema__(:fields)
      assert :persona in fields
      assert :question in fields
      assert :approval_blocker in fields
    end
  end
end
