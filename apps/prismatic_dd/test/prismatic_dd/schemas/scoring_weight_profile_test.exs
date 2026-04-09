defmodule PrismaticDd.Schemas.ScoringWeightProfileTest do
  @moduledoc """
  Tests for ScoringWeightProfile Ecto schema.
  TACH: Test coverage for apps/prismatic_dd/lib/prismatic_dd/schemas/scoring_weight_profile.ex
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.ScoringWeightProfile

  @valid_weights %{
    "legal" => 0.25,
    "financial" => 0.25,
    "integrity" => 0.25,
    "evidence" => 0.25
  }

  describe "changeset/2" do
    test "requires profile_name and weights" do
      changeset = ScoringWeightProfile.changeset(%ScoringWeightProfile{}, %{})
      refute changeset.valid?
      assert %{profile_name: ["can't be blank"]} = errors_on(changeset)
      assert %{weights: ["can't be blank"]} = errors_on(changeset)
    end

    test "accepts all four required dimensions with string keys summing to 1.0" do
      changeset =
        ScoringWeightProfile.changeset(%ScoringWeightProfile{}, %{
          profile_name: "default",
          weights: @valid_weights
        })

      assert changeset.valid?
    end

    test "accepts atom keys for the four known dimensions" do
      weights = %{legal: 0.25, financial: 0.25, integrity: 0.25, evidence: 0.25}

      changeset =
        ScoringWeightProfile.changeset(%ScoringWeightProfile{}, %{
          profile_name: "default",
          weights: weights
        })

      assert changeset.valid?
    end

    test "rejects weights missing a required dimension" do
      weights = %{"legal" => 0.5, "financial" => 0.5}

      changeset =
        ScoringWeightProfile.changeset(%ScoringWeightProfile{}, %{
          profile_name: "default",
          weights: weights
        })

      refute changeset.valid?
      assert %{weights: [message]} = errors_on(changeset)
      assert message =~ "missing dimensions"
      assert message =~ "integrity"
      assert message =~ "evidence"
    end

    test "rejects weights that do not sum to 1.0" do
      weights = %{"legal" => 0.3, "financial" => 0.3, "integrity" => 0.3, "evidence" => 0.3}

      changeset =
        ScoringWeightProfile.changeset(%ScoringWeightProfile{}, %{
          profile_name: "default",
          weights: weights
        })

      refute changeset.valid?
      assert %{weights: [message]} = errors_on(changeset)
      assert message =~ "must sum to 1.0"
      assert message =~ "1.2"
    end

    test "rejects non-map weights" do
      changeset =
        ScoringWeightProfile.changeset(%ScoringWeightProfile{}, %{
          profile_name: "default",
          weights: "not a map"
        })

      refute changeset.valid?
    end

    test "rejects profile_name longer than 200 chars" do
      changeset =
        ScoringWeightProfile.changeset(%ScoringWeightProfile{}, %{
          profile_name: String.duplicate("x", 201),
          weights: @valid_weights
        })

      refute changeset.valid?
      assert %{profile_name: [message]} = errors_on(changeset)
      assert message =~ "should be at most 200"
    end

    test "accepts optional fields" do
      changeset =
        ScoringWeightProfile.changeset(%ScoringWeightProfile{}, %{
          profile_name: "financial_dd",
          weights: @valid_weights,
          source_reconciliation_id: Ecto.UUID.generate(),
          learning_rate: 0.05,
          changes: [%{"dimension" => "legal", "before" => 0.2, "after" => 0.25, "delta" => 0.05}],
          reason: "adaptive update from reconciliation 42"
        })

      assert changeset.valid?
    end
  end

  ## -- Helpers ----------------------------------------------------------------

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
