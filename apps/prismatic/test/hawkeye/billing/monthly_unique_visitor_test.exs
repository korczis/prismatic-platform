defmodule Hawkeye.Billing.MonthlyUniqueVisitorTest do
  @moduledoc """
  Tests for MonthlyUniqueVisitor schema and helper functions.

  Focuses on the CRITICAL BILLING DECISION for visitor key definition
  and database constraint enforcement for billing safety.
  """

  use Prismatic.DataCase, async: true

  alias Hawkeye.Billing.MonthlyUniqueVisitor
  alias Prismatic.Repo

  @valid_attrs %{
    workspace_id: "01234567-89ab-cdef-0123-456789abcdef",
    year_month: "2025-12",
    visitor_hash: "a1b2c3d4e5f6789012345678901234567890123456789012345678901234567890",
    first_seen_at: ~U[2025-12-24 15:30:00Z],
    last_seen_at: ~U[2025-12-24 15:30:00Z]
  }

  describe "changeset/2" do
    test "valid changeset with all required fields" do
      changeset = MonthlyUniqueVisitor.changeset(%MonthlyUniqueVisitor{}, @valid_attrs)
      assert changeset.valid?
    end

    test "requires all fields" do
      changeset = MonthlyUniqueVisitor.changeset(%MonthlyUniqueVisitor{}, %{})

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).workspace_id
      assert "can't be blank" in errors_on(changeset).year_month
      assert "can't be blank" in errors_on(changeset).visitor_hash
      assert "can't be blank" in errors_on(changeset).first_seen_at
      assert "can't be blank" in errors_on(changeset).last_seen_at
    end

    test "validates year_month format" do
      # Valid formats
      valid_months = ["2025-01", "2025-12", "2030-06", "2020-11"]

      for month <- valid_months do
        attrs = Map.put(@valid_attrs, :year_month, month)
        changeset = MonthlyUniqueVisitor.changeset(%MonthlyUniqueVisitor{}, attrs)
        assert changeset.valid?, "#{month} should be valid"
      end

      # Invalid formats
      invalid_months = [
        # Missing leading zero
        "2025-1",
        # Two-digit year
        "25-12",
        # Invalid month
        "2025-13",
        # Invalid month
        "2025-00",
        # Wrong separator
        "2025/12",
        # No separator
        "202512",
        # Text month
        "2025-Dec",
        # Empty
        "",
        # Too specific
        "2025-12-01"
      ]

      for month <- invalid_months do
        attrs = Map.put(@valid_attrs, :year_month, month)
        changeset = MonthlyUniqueVisitor.changeset(%MonthlyUniqueVisitor{}, attrs)
        refute changeset.valid?, "#{month} should be invalid"
        assert "must be YYYY-MM format" in errors_on(changeset).year_month
      end
    end

    test "validates visitor_hash format and length" do
      # Valid SHA256 hex
      valid_hash = String.duplicate("a", 64)
      attrs = Map.put(@valid_attrs, :visitor_hash, valid_hash)
      changeset = MonthlyUniqueVisitor.changeset(%MonthlyUniqueVisitor{}, attrs)
      assert changeset.valid?

      # Mixed case should be invalid (lowercase required)
      mixed_case = String.duplicate("A", 64)
      attrs = Map.put(@valid_attrs, :visitor_hash, mixed_case)
      changeset = MonthlyUniqueVisitor.changeset(%MonthlyUniqueVisitor{}, attrs)
      refute changeset.valid?
      assert "must be lowercase hex SHA256" in errors_on(changeset).visitor_hash

      # Wrong length
      short_hash = String.duplicate("a", 32)
      attrs = Map.put(@valid_attrs, :visitor_hash, short_hash)
      changeset = MonthlyUniqueVisitor.changeset(%MonthlyUniqueVisitor{}, attrs)
      refute changeset.valid?
      assert "must be 64-char SHA256 hex" in errors_on(changeset).visitor_hash

      # Invalid characters
      invalid_hash = String.duplicate("g", 64)
      attrs = Map.put(@valid_attrs, :visitor_hash, invalid_hash)
      changeset = MonthlyUniqueVisitor.changeset(%MonthlyUniqueVisitor{}, attrs)
      refute changeset.valid?
      assert "must be lowercase hex SHA256" in errors_on(changeset).visitor_hash
    end
  end

  describe "database constraints" do
    test "unique constraint prevents duplicate visitors" do
      # Insert first record
      {:ok, _record1} =
        %MonthlyUniqueVisitor{}
        |> MonthlyUniqueVisitor.changeset(@valid_attrs)
        |> Repo.insert()

      # Try to insert duplicate
      assert {:error, changeset} =
               %MonthlyUniqueVisitor{}
               |> MonthlyUniqueVisitor.changeset(@valid_attrs)
               |> Repo.insert()

      # Should fail with uniqueness constraint
      refute changeset.valid?

      assert "visitor already tracked for this workspace and month" in errors_on(changeset).workspace_id
    end

    test "unique constraint allows same visitor in different months" do
      # Insert for December
      {:ok, _record1} =
        %MonthlyUniqueVisitor{}
        |> MonthlyUniqueVisitor.changeset(@valid_attrs)
        |> Repo.insert()

      # Insert same visitor for January - should succeed
      january_attrs = Map.put(@valid_attrs, :year_month, "2026-01")

      {:ok, _record2} =
        %MonthlyUniqueVisitor{}
        |> MonthlyUniqueVisitor.changeset(january_attrs)
        |> Repo.insert()
    end

    test "unique constraint allows same visitor in different workspaces" do
      workspace_2 = "02345678-9abc-def0-1234-56789abcdef0"

      # Insert for workspace 1
      {:ok, _record1} =
        %MonthlyUniqueVisitor{}
        |> MonthlyUniqueVisitor.changeset(@valid_attrs)
        |> Repo.insert()

      # Insert same visitor for workspace 2 - should succeed
      workspace_2_attrs = Map.put(@valid_attrs, :workspace_id, workspace_2)

      {:ok, _record2} =
        %MonthlyUniqueVisitor{}
        |> MonthlyUniqueVisitor.changeset(workspace_2_attrs)
        |> Repo.insert()
    end

    test "unique constraint allows different visitors in same workspace/month" do
      visitor_hash_2 = "b1c2d3e4f5678901234567890123456789012345678901234567890123456789"

      # Insert first visitor
      {:ok, _record1} =
        %MonthlyUniqueVisitor{}
        |> MonthlyUniqueVisitor.changeset(@valid_attrs)
        |> Repo.insert()

      # Insert different visitor - should succeed
      different_visitor_attrs = Map.put(@valid_attrs, :visitor_hash, visitor_hash_2)

      {:ok, _record2} =
        %MonthlyUniqueVisitor{}
        |> MonthlyUniqueVisitor.changeset(different_visitor_attrs)
        |> Repo.insert()
    end
  end

  describe "hash_visitor_id/1" do
    test "generates SHA256 hash" do
      visitor_id = "01234567-89ab-cdef-0123-456789abcdef"
      hash = MonthlyUniqueVisitor.hash_visitor_id(visitor_id)

      # Should be 64 character lowercase hex
      assert String.length(hash) == 64
      assert hash =~ ~r/^[a-f0-9]{64}$/
    end

    test "is deterministic" do
      visitor_id = "01234567-89ab-cdef-0123-456789abcdef"

      hash1 = MonthlyUniqueVisitor.hash_visitor_id(visitor_id)
      hash2 = MonthlyUniqueVisitor.hash_visitor_id(visitor_id)

      assert hash1 == hash2
    end

    test "produces different hashes for different inputs" do
      visitor_id_1 = "01234567-89ab-cdef-0123-456789abcdef"
      visitor_id_2 = "02345678-9abc-def0-1234-56789abcdef0"

      hash1 = MonthlyUniqueVisitor.hash_visitor_id(visitor_id_1)
      hash2 = MonthlyUniqueVisitor.hash_visitor_id(visitor_id_2)

      assert hash1 != hash2
    end

    test "handles binary and string inputs" do
      visitor_id = "01234567-89ab-cdef-0123-456789abcdef"

      string_hash = MonthlyUniqueVisitor.hash_visitor_id(visitor_id)
      binary_hash = MonthlyUniqueVisitor.hash_visitor_id(visitor_id)

      assert string_hash == binary_hash
    end

    test "produces valid hash that passes validation" do
      visitor_id = "01234567-89ab-cdef-0123-456789abcdef"
      hash = MonthlyUniqueVisitor.hash_visitor_id(visitor_id)

      attrs = Map.put(@valid_attrs, :visitor_hash, hash)
      changeset = MonthlyUniqueVisitor.changeset(%MonthlyUniqueVisitor{}, attrs)

      assert changeset.valid?
    end

    test "handles edge case inputs" do
      edge_cases = [
        "",
        "short",
        "very-long-visitor-id-that-exceeds-normal-uuid-length-12345678901234567890",
        "special-chars-!@#$%^&*()",
        "unicode-chars-üñíçødé",
        "123456789"
      ]

      for input <- edge_cases do
        hash = MonthlyUniqueVisitor.hash_visitor_id(input)
        assert String.length(hash) == 64
        assert hash =~ ~r/^[a-f0-9]{64}$/
      end
    end
  end

  describe "format_year_month/1" do
    test "formats datetime correctly" do
      datetime = ~U[2025-12-24 15:30:45.123456Z]
      result = MonthlyUniqueVisitor.format_year_month(datetime)

      assert result == "2025-12"
    end

    test "handles edge cases" do
      test_cases = [
        {~U[2025-01-01 00:00:00Z], "2025-01"},
        {~U[2025-12-31 23:59:59Z], "2025-12"},
        # Leap year
        {~U[2020-02-29 12:00:00Z], "2020-02"},
        {~U[2030-11-15 14:30:00Z], "2030-11"},
        # Y2K era
        {~U[1999-06-01 00:00:00Z], "1999-06"}
      ]

      for {datetime, expected} <- test_cases do
        result = MonthlyUniqueVisitor.format_year_month(datetime)
        assert result == expected
      end
    end

    test "zero-pads single digit months" do
      # Test months 1-9 are zero-padded
      for month <- 1..9 do
        datetime = %DateTime{
          year: 2025,
          month: month,
          day: 15,
          hour: 12,
          minute: 0,
          second: 0,
          microsecond: {0, 6},
          time_zone: "Etc/UTC",
          zone_abbr: "UTC",
          utc_offset: 0,
          std_offset: 0
        }

        result = MonthlyUniqueVisitor.format_year_month(datetime)
        expected = "2025-#{String.pad_leading(Integer.to_string(month), 2, "0")}"
        assert result == expected
      end
    end
  end

  describe "current_year_month/0" do
    test "returns current month in correct format" do
      result = MonthlyUniqueVisitor.current_year_month()

      # Should match YYYY-MM format
      assert result =~ ~r/^\d{4}-\d{2}$/

      # Should be current month
      now = DateTime.utc_now()
      expected = MonthlyUniqueVisitor.format_year_month(now)
      assert result == expected
    end
  end

  describe "integration with visitor intelligence system" do
    test "hash is compatible with visitor_id from VisitorSession" do
      # Simulate visitor_id format from VisitorSession schema
      visitor_id = Ecto.UUID.generate()
      hash = MonthlyUniqueVisitor.hash_visitor_id(visitor_id)

      # Should produce valid hash for database storage
      attrs = Map.put(@valid_attrs, :visitor_hash, hash)
      changeset = MonthlyUniqueVisitor.changeset(%MonthlyUniqueVisitor{}, attrs)

      assert changeset.valid?

      # Should be insertable into database
      {:ok, record} = Repo.insert(changeset)
      assert record.visitor_hash == hash
    end

    test "different UUID formats produce consistent results" do
      # Test with different UUID representations
      uuid_formats = [
        # Standard format
        "01234567-89ab-cdef-0123-456789abcdef",
        # No dashes
        "0123456789abcdef0123456789abcdef",
        # Mixed case
        "01234567-89AB-CDEF-0123-456789ABCDEF"
      ]

      # Each should produce a valid hash
      hashes = Enum.map(uuid_formats, &MonthlyUniqueVisitor.hash_visitor_id/1)

      for hash <- hashes do
        assert String.length(hash) == 64
        assert hash =~ ~r/^[a-f0-9]{64}$/
      end

      # Different formats should produce different hashes (no normalization)
      assert Enum.uniq(hashes) |> length() == 3
    end
  end

  describe "billing safety documentation compliance" do
    test "visitor key decision is properly documented in schema" do
      # This test verifies that the CRITICAL BILLING DECISION is documented
      # by checking the moduledoc contains the required information

      {:docs_v1, _, :elixir, _, %{"en" => moduledoc}, _, _} =
        Code.fetch_docs(MonthlyUniqueVisitor)

      assert moduledoc =~ "CRITICAL BILLING DECISION"
      assert moduledoc =~ "visitor_id"
      assert moduledoc =~ "VisitorSession"
      assert moduledoc =~ "SHA256"
      assert moduledoc =~ "billing safety"
    end

    test "schema fields match billing requirements" do
      schema = MonthlyUniqueVisitor.__schema__(:fields)

      required_fields = [
        :id,
        :workspace_id,
        :year_month,
        :visitor_hash,
        :first_seen_at,
        :last_seen_at,
        :inserted_at,
        :updated_at
      ]

      for field <- required_fields do
        assert field in schema, "Required billing field #{field} missing from schema"
      end

      # Verify field types
      assert MonthlyUniqueVisitor.__schema__(:type, :workspace_id) == :binary_id
      assert MonthlyUniqueVisitor.__schema__(:type, :year_month) == :string
      assert MonthlyUniqueVisitor.__schema__(:type, :visitor_hash) == :string
      assert MonthlyUniqueVisitor.__schema__(:type, :first_seen_at) == :utc_datetime
      assert MonthlyUniqueVisitor.__schema__(:type, :last_seen_at) == :utc_datetime
    end
  end
end
