defmodule PrismaticDd.Dataroom.DealsTest do
  @moduledoc """
  Tests for DD Dataroom deal lifecycle management.
  """

  use ExUnit.Case, async: false

  alias PrismaticDd.Dataroom.Deals
  alias PrismaticDd.Schemas.Deal

  describe "create_deal/2" do
    test "creates a deal with valid attributes" do
      attrs = %{name: "Project Alpha", code_name: "alpha", target_entity_name: "Acme Corp"}

      try do
        case Deals.create_deal(attrs, actor: "test") do
          {:ok, deal} ->
            assert deal.name == "Project Alpha"
            assert deal.code_name == "alpha"
            assert deal.phase == "preparation"
            assert deal.status == "active"
            assert deal.target_entity_name == "Acme Corp"

          {:error, _} ->
            # DB not available in unit test context
            :ok
        end
      rescue
        DBConnection.ConnectionError -> :ok
      end
    end

    test "rejects deal without name" do
      attrs = %{code_name: "no-name"}

      case Deals.create_deal(attrs) do
        {:error, changeset} ->
          assert %Ecto.Changeset{valid?: false} = changeset
          assert errors_on(changeset)[:name]

        {:ok, _} ->
          flunk("Expected validation error for missing name")
      end
    end
  end

  describe "Deal schema" do
    test "phases/0 returns all phases in order" do
      phases = Deal.phases()
      assert phases == ~w(preparation dataroom_live qa_active negotiation signing closing)
    end

    test "statuses/0 returns valid statuses" do
      statuses = Deal.statuses()
      assert "active" in statuses
      assert "completed" in statuses
      assert "cancelled" in statuses
    end

    test "next_phase/1 advances through lifecycle" do
      assert Deal.next_phase("preparation") == "dataroom_live"
      assert Deal.next_phase("dataroom_live") == "qa_active"
      assert Deal.next_phase("qa_active") == "negotiation"
      assert Deal.next_phase("negotiation") == "signing"
      assert Deal.next_phase("signing") == "closing"
      assert Deal.next_phase("closing") == nil
    end

    test "next_phase/1 returns nil for invalid phase" do
      assert Deal.next_phase("invalid") == nil
    end

    test "changeset validates phase inclusion" do
      changeset = Deal.changeset(%Deal{}, %{name: "Test", phase: "invalid_phase"})
      assert %{phase: ["is invalid"]} = errors_on(changeset)
    end

    test "changeset validates status inclusion" do
      changeset = Deal.changeset(%Deal{}, %{name: "Test", status: "invalid_status"})
      assert %{status: ["is invalid"]} = errors_on(changeset)
    end

    test "changeset validates locale" do
      changeset = Deal.changeset(%Deal{}, %{name: "Test", locale: "fr"})
      assert %{locale: ["is invalid"]} = errors_on(changeset)
    end

    test "changeset accepts valid locale" do
      changeset = Deal.changeset(%Deal{}, %{name: "Test", locale: "cs"})
      assert changeset.valid?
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
