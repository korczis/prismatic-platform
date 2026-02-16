defmodule PrismaticDd.Capital.IntakeTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Capital.Intake

  @valid_attrs %{
    transaction_type: :acquisition,
    capital_size_range: :range_10m_50m,
    jurisdiction: "Czech Republic",
    target_entity: "Acme Corp s.r.o.",
    stakeholders: ["Jan Novak", "Eva Svobodova"],
    risk_hypothesis:
      "Target entity has undisclosed liabilities from 2023 restructuring that may affect valuation significantly",
    urgency_level: :standard,
    confidentiality_level: :standard,
    contact_email: "analyst@example.com",
    consent: true
  }

  describe "changeset/1" do
    test "valid attrs produce valid changeset" do
      changeset = Intake.changeset(@valid_attrs)
      assert changeset.valid?
    end

    test "missing required fields produce invalid changeset" do
      changeset = Intake.changeset(%{})
      refute changeset.valid?

      errors = errors_on(changeset)
      assert "can't be blank" in errors[:transaction_type]
      assert "can't be blank" in errors[:capital_size_range]
      assert "can't be blank" in errors[:jurisdiction]
      assert "can't be blank" in errors[:target_entity]
      assert "can't be blank" in errors[:risk_hypothesis]
      assert "can't be blank" in errors[:contact_email]
      assert "can't be blank" in errors[:consent]
    end

    test "invalid transaction_type rejected" do
      changeset = Intake.changeset(%{@valid_attrs | transaction_type: :hostile_takeover})
      refute changeset.valid?
    end

    test "invalid capital_size_range rejected" do
      changeset = Intake.changeset(%{@valid_attrs | capital_size_range: :billion})
      refute changeset.valid?
    end

    test "invalid urgency_level rejected" do
      changeset = Intake.changeset(%{@valid_attrs | urgency_level: :asap})
      refute changeset.valid?
    end

    test "invalid confidentiality_level rejected" do
      changeset = Intake.changeset(%{@valid_attrs | confidentiality_level: :top_secret})
      refute changeset.valid?
    end

    test "short jurisdiction rejected" do
      changeset = Intake.changeset(%{@valid_attrs | jurisdiction: "X"})
      refute changeset.valid?
      assert "should be at least 2 character(s)" in errors_on(changeset)[:jurisdiction]
    end

    test "short target_entity rejected" do
      changeset = Intake.changeset(%{@valid_attrs | target_entity: "A"})
      refute changeset.valid?
    end

    test "short risk_hypothesis rejected" do
      changeset = Intake.changeset(%{@valid_attrs | risk_hypothesis: "too short"})
      refute changeset.valid?
      assert "should be at least 20 character(s)" in errors_on(changeset)[:risk_hypothesis]
    end

    test "invalid email rejected" do
      changeset = Intake.changeset(%{@valid_attrs | contact_email: "not-an-email"})
      refute changeset.valid?
      assert "must be a valid email address" in errors_on(changeset)[:contact_email]
    end

    test "consent false rejected" do
      changeset = Intake.changeset(%{@valid_attrs | consent: false})
      refute changeset.valid?
      assert "authorization consent is required" in errors_on(changeset)[:consent]
    end

    test "empty stakeholder entries filtered by Ecto cast" do
      # Ecto's {:array, :string} cast automatically filters empty/whitespace strings
      changeset = Intake.changeset(%{@valid_attrs | stakeholders: ["valid", ""]})
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :stakeholders) == ["valid"]
    end
  end

  describe "label functions" do
    test "transaction_type_label covers all types" do
      for tt <- Intake.transaction_types() do
        label = Intake.transaction_type_label(tt)
        assert is_binary(label)
        assert label != ""
      end
    end

    test "capital_size_label covers all ranges" do
      for cs <- Intake.capital_size_ranges() do
        label = Intake.capital_size_label(cs)
        assert is_binary(label)
        assert label != ""
      end
    end

    test "urgency_label covers all levels" do
      for ul <- Intake.urgency_levels() do
        label = Intake.urgency_label(ul)
        assert is_binary(label)
        assert label != ""
      end
    end

    test "confidentiality_label covers all levels" do
      for cl <- Intake.confidentiality_levels() do
        label = Intake.confidentiality_label(cl)
        assert is_binary(label)
        assert label != ""
      end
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
