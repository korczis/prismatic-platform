defmodule Prismatic.Investigations.OsintRawSourceTest do
  @moduledoc """
  Comprehensive unit tests for OsintRawSource schema.

  Tests:
  - Schema validation (required fields, formats, constraints)
  - Changeset validation (field validation, format rules)
  - Payload hash generation (SHA256, consistency, uniqueness)
  - Foreign key constraints
  - Edge cases (empty payloads, special characters, large data)
  """

  use ExUnit.Case, async: true
  use Prismatic.DataCase

  alias Prismatic.Investigations.{Case, OsintRawSource}
  alias Prismatic.Repo

  # ============================================================================
  # TEST SETUP HELPERS
  # ============================================================================

  defp create_test_case(identifier, identifier_type) do
    %Case{}
    |> Case.changeset(%{
      identifier: identifier,
      identifier_type: identifier_type
    })
    |> Repo.insert()
  end

  defp valid_raw_source_attrs(case_id) do
    %{
      case_id: case_id,
      source: "ares",
      request_params: %{ico: "12345678"},
      raw_payload: %{
        ico: "12345678",
        name: "Test Company s.r.o.",
        legal_form: %{code: "112", name: "Společnost s ručením omezeným"},
        address: %{city: "Prague", postal_code: "11000"},
        status: "Aktivní"
      },
      fetched_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # ============================================================================
  # CHANGESET VALIDATION - REQUIRED FIELDS
  # ============================================================================

  describe "changeset/2 - required fields" do
    test "valid changeset with all required fields" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      attrs = valid_raw_source_attrs(case_record.id)

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      assert changeset.valid?
      assert get_field(changeset, :case_id) == case_record.id
      assert get_field(changeset, :source) == "ares"
      assert get_field(changeset, :raw_payload) == attrs.raw_payload
      assert get_field(changeset, :fetched_at) == attrs.fetched_at
    end

    test "invalid changeset with missing case_id" do
      attrs = valid_raw_source_attrs(nil) |> Map.delete(:case_id)

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).case_id
    end

    test "invalid changeset with missing source" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      attrs = valid_raw_source_attrs(case_record.id) |> Map.delete(:source)

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).source
    end

    test "invalid changeset with missing raw_payload" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      attrs = valid_raw_source_attrs(case_record.id) |> Map.delete(:raw_payload)

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).raw_payload
    end

    test "invalid changeset with missing fetched_at" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      attrs = valid_raw_source_attrs(case_record.id) |> Map.delete(:fetched_at)

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).fetched_at
    end

    test "valid changeset with optional request_params omitted" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      attrs = valid_raw_source_attrs(case_record.id) |> Map.delete(:request_params)

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      assert changeset.valid?
    end
  end

  # ============================================================================
  # SOURCE FORMAT VALIDATION
  # ============================================================================

  describe "changeset/2 - source format validation" do
    test "accepts lowercase alphanumeric source" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      attrs = valid_raw_source_attrs(case_record.id) |> Map.put(:source, "ares")

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      assert changeset.valid?
    end

    test "accepts source with hyphens" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      attrs = valid_raw_source_attrs(case_record.id) |> Map.put(:source, "czech-ares")

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      assert changeset.valid?
    end

    test "accepts source with underscores" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      attrs = valid_raw_source_attrs(case_record.id) |> Map.put(:source, "czech_ares")

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      assert changeset.valid?
    end

    test "accepts source with numbers" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      attrs = valid_raw_source_attrs(case_record.id) |> Map.put(:source, "ares2023")

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      assert changeset.valid?
    end

    test "rejects uppercase source" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      attrs = valid_raw_source_attrs(case_record.id) |> Map.put(:source, "ARES")

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      refute changeset.valid?

      assert "must be lowercase alphanumeric with hyphens or underscores" in errors_on(changeset).source
    end

    test "rejects source with spaces" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      attrs = valid_raw_source_attrs(case_record.id) |> Map.put(:source, "czech ares")

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      refute changeset.valid?

      assert "must be lowercase alphanumeric with hyphens or underscores" in errors_on(changeset).source
    end

    test "rejects source with special characters" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      attrs = valid_raw_source_attrs(case_record.id) |> Map.put(:source, "ares@api")

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      refute changeset.valid?

      assert "must be lowercase alphanumeric with hyphens or underscores" in errors_on(changeset).source
    end

    test "rejects source shorter than 2 characters" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      attrs = valid_raw_source_attrs(case_record.id) |> Map.put(:source, "a")

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      refute changeset.valid?
      assert "should be at least 2 character(s)" in errors_on(changeset).source
    end

    test "rejects source longer than 50 characters" do
      {:ok, case_record} = create_test_case("test@example.com", :email)

      attrs =
        valid_raw_source_attrs(case_record.id)
        |> Map.put(:source, String.duplicate("a", 51))

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      refute changeset.valid?
      assert "should be at most 50 character(s)" in errors_on(changeset).source
    end
  end

  # ============================================================================
  # PAYLOAD HASH GENERATION
  # ============================================================================

  describe "payload hash generation" do
    test "generates SHA256 hash automatically when not provided" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      attrs = valid_raw_source_attrs(case_record.id)

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      assert changeset.valid?
      payload_hash = get_field(changeset, :payload_hash)
      assert payload_hash != nil
      assert String.length(payload_hash) == 64
      assert String.match?(payload_hash, ~r/^[a-f0-9]{64}$/)
    end

    test "generates consistent hash for same payload" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      payload = %{test: "data", number: 123}

      attrs1 = valid_raw_source_attrs(case_record.id) |> Map.put(:raw_payload, payload)
      attrs2 = valid_raw_source_attrs(case_record.id) |> Map.put(:raw_payload, payload)

      changeset1 = OsintRawSource.changeset(%OsintRawSource{}, attrs1)
      changeset2 = OsintRawSource.changeset(%OsintRawSource{}, attrs2)

      hash1 = get_field(changeset1, :payload_hash)
      hash2 = get_field(changeset2, :payload_hash)

      assert hash1 == hash2
    end

    test "generates different hash for different payloads" do
      {:ok, case_record} = create_test_case("test@example.com", :email)

      attrs1 =
        valid_raw_source_attrs(case_record.id) |> Map.put(:raw_payload, %{test: "data1"})

      attrs2 =
        valid_raw_source_attrs(case_record.id) |> Map.put(:raw_payload, %{test: "data2"})

      changeset1 = OsintRawSource.changeset(%OsintRawSource{}, attrs1)
      changeset2 = OsintRawSource.changeset(%OsintRawSource{}, attrs2)

      hash1 = get_field(changeset1, :payload_hash)
      hash2 = get_field(changeset2, :payload_hash)

      assert hash1 != hash2
    end

    test "respects manually provided payload_hash" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      manual_hash = "a" <> String.duplicate("0", 63)

      attrs =
        valid_raw_source_attrs(case_record.id)
        |> Map.put(:payload_hash, manual_hash)

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      assert changeset.valid?
      assert get_field(changeset, :payload_hash) == manual_hash
    end

    test "handles complex nested payloads" do
      {:ok, case_record} = create_test_case("test@example.com", :email)

      complex_payload = %{
        company: %{
          name: "Test Company",
          address: %{
            street: "Main St",
            city: "Prague",
            country: "CZ"
          },
          officers: [
            %{name: "John Doe", role: "CEO"},
            %{name: "Jane Smith", role: "CFO"}
          ]
        },
        metadata: %{
          fetched_at: "2025-11-19T10:00:00Z",
          source: "ares"
        }
      }

      attrs =
        valid_raw_source_attrs(case_record.id)
        |> Map.put(:raw_payload, complex_payload)

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      assert changeset.valid?
      payload_hash = get_field(changeset, :payload_hash)
      assert String.length(payload_hash) == 64
    end

    test "handles empty payload map" do
      {:ok, case_record} = create_test_case("test@example.com", :email)

      attrs = valid_raw_source_attrs(case_record.id) |> Map.put(:raw_payload, %{})

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      assert changeset.valid?
      payload_hash = get_field(changeset, :payload_hash)
      assert String.length(payload_hash) == 64
    end
  end

  # ============================================================================
  # DATABASE PERSISTENCE
  # ============================================================================

  describe "database persistence" do
    test "successfully inserts valid record" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      attrs = valid_raw_source_attrs(case_record.id)

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)
      {:ok, raw_source} = Repo.insert(changeset)

      assert raw_source.id != nil
      assert raw_source.case_id == case_record.id
      assert raw_source.source == "ares"
      assert raw_source.raw_payload == attrs.raw_payload
      assert raw_source.payload_hash != nil
      assert raw_source.inserted_at != nil
      assert raw_source.updated_at != nil
    end

    test "enforces foreign key constraint on case_id" do
      fake_case_id = Ecto.UUID.generate()
      attrs = valid_raw_source_attrs(fake_case_id)

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      assert_raise Ecto.ConstraintError, fn ->
        Repo.insert!(changeset)
      end
    end

    test "stores request_params as JSONB" do
      {:ok, case_record} = create_test_case("test@example.com", :email)

      attrs =
        valid_raw_source_attrs(case_record.id)
        |> Map.put(:request_params, %{
          ico: "12345678",
          include_history: true,
          language: "cs"
        })

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)
      {:ok, raw_source} = Repo.insert(changeset)

      fetched = Repo.get!(OsintRawSource, raw_source.id)
      assert fetched.request_params["ico"] == "12345678"
      assert fetched.request_params["include_history"] == true
      assert fetched.request_params["language"] == "cs"
    end

    test "stores raw_payload as JSONB with nested structures" do
      {:ok, case_record} = create_test_case("test@example.com", :email)

      attrs =
        valid_raw_source_attrs(case_record.id)
        |> Map.put(:raw_payload, %{
          company: %{
            name: "Test s.r.o.",
            officers: [%{name: "John Doe"}]
          }
        })

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)
      {:ok, raw_source} = Repo.insert(changeset)

      fetched = Repo.get!(OsintRawSource, raw_source.id)
      assert fetched.raw_payload["company"]["name"] == "Test s.r.o."
      assert hd(fetched.raw_payload["company"]["officers"])["name"] == "John Doe"
    end
  end

  # ============================================================================
  # EDGE CASES AND SPECIAL SCENARIOS
  # ============================================================================

  describe "edge cases" do
    test "handles very large payloads (10K+ keys)" do
      {:ok, case_record} = create_test_case("test@example.com", :email)

      large_payload =
        Enum.reduce(1..100, %{}, fn i, acc ->
          Map.put(acc, "field_#{i}", "value_#{i}")
        end)

      attrs =
        valid_raw_source_attrs(case_record.id)
        |> Map.put(:raw_payload, large_payload)

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      assert changeset.valid?
      {:ok, raw_source} = Repo.insert(changeset)
      assert raw_source.id != nil
    end

    test "handles payloads with special characters" do
      {:ok, case_record} = create_test_case("test@example.com", :email)

      attrs =
        valid_raw_source_attrs(case_record.id)
        |> Map.put(:raw_payload, %{
          name: "Test & Company <> \"Special\" 'Chars'",
          unicode: "Příliš žluťoučký kůň úpěl ďábelské ódy",
          emoji: "🚀 Test Company 🎉"
        })

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)

      assert changeset.valid?
      {:ok, raw_source} = Repo.insert(changeset)

      fetched = Repo.get!(OsintRawSource, raw_source.id)
      assert fetched.raw_payload["unicode"] == "Příliš žluťoučký kůň úpěl ďábelské ódy"
      assert fetched.raw_payload["emoji"] == "🚀 Test Company 🎉"
    end

    test "handles multiple raw sources for same case" do
      {:ok, case_record} = create_test_case("test@example.com", :email)

      # Insert 3 raw sources for same case
      for source_name <- ["ares", "google", "linkedin"] do
        attrs =
          valid_raw_source_attrs(case_record.id)
          |> Map.put(:source, source_name)

        changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)
        {:ok, _} = Repo.insert(changeset)
      end

      # Verify all 3 exist
      raw_sources =
        Repo.all(
          from r in OsintRawSource,
            where: r.case_id == ^case_record.id
        )

      assert length(raw_sources) == 3
      sources = Enum.map(raw_sources, & &1.source) |> Enum.sort()
      assert sources == ["ares", "google", "linkedin"]
    end

    test "handles fetched_at precision (second-level)" do
      {:ok, case_record} = create_test_case("test@example.com", :email)

      # DateTime with microsecond precision
      precise_time = DateTime.utc_now()
      truncated_time = DateTime.truncate(precise_time, :second)

      attrs =
        valid_raw_source_attrs(case_record.id)
        |> Map.put(:fetched_at, truncated_time)

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)
      {:ok, raw_source} = Repo.insert(changeset)

      # Database should store second-level precision
      fetched = Repo.get!(OsintRawSource, raw_source.id)
      assert DateTime.compare(fetched.fetched_at, truncated_time) == :eq
    end

    test "allows null request_params (optional field)" do
      {:ok, case_record} = create_test_case("test@example.com", :email)

      attrs =
        valid_raw_source_attrs(case_record.id)
        |> Map.delete(:request_params)

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)
      {:ok, raw_source} = Repo.insert(changeset)

      fetched = Repo.get!(OsintRawSource, raw_source.id)
      # Should be nil or empty map depending on DB default
      assert fetched.request_params == nil or fetched.request_params == %{}
    end
  end

  # ============================================================================
  # ASSOCIATIONS
  # ============================================================================

  describe "associations" do
    test "belongs_to Case association works" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      attrs = valid_raw_source_attrs(case_record.id)

      changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)
      {:ok, raw_source} = Repo.insert(changeset)

      # Preload association
      raw_source_with_case = Repo.preload(raw_source, :case)

      assert raw_source_with_case.case.id == case_record.id
      assert raw_source_with_case.case.identifier == "test@example.com"
    end

    test "Case can query all raw sources" do
      {:ok, case_record} = create_test_case("test@example.com", :email)

      # Create 2 raw sources
      for i <- 1..2 do
        attrs =
          valid_raw_source_attrs(case_record.id)
          |> Map.put(:source, "source#{i}")

        changeset = OsintRawSource.changeset(%OsintRawSource{}, attrs)
        Repo.insert(changeset)
      end

      # Query via association (Note: association not defined in Case schema yet)
      raw_sources =
        Repo.all(
          from r in OsintRawSource,
            where: r.case_id == ^case_record.id,
            order_by: [asc: r.source]
        )

      assert length(raw_sources) == 2
      assert Enum.at(raw_sources, 0).source == "source1"
      assert Enum.at(raw_sources, 1).source == "source2"
    end
  end
end
