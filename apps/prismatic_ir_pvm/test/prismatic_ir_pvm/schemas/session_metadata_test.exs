defmodule PrismaticIrPvm.Schemas.SessionMetadataTest do
  @moduledoc """
  Tests for SessionMetadata schema.

  Implements PLAT-103: Storage Infrastructure Setup (Phase 1)
  """
  use PrismaticIrPvm.DataCase, async: true

  alias PrismaticIrPvm.Schemas.SessionMetadata

  @valid_attrs %{
    session_date: ~D[2025-11-17],
    original_file_path: ".claude/session-context/2025-11-17-test-session.md",
    compression_level: 1,
    tags: ["test", "osint"],
    quality_score: 95,
    metadata: %{"agent" => "test-agent"}
  }

  describe "changeset/2" do
    test "valid attributes create a valid changeset" do
      changeset = SessionMetadata.changeset(%SessionMetadata{}, @valid_attrs)

      assert changeset.valid?
      assert get_change(changeset, :session_date) == ~D[2025-11-17]
      assert get_change(changeset, :compression_level) == 1
      assert get_change(changeset, :quality_score) == 95
    end

    test "requires session_date" do
      attrs = Map.delete(@valid_attrs, :session_date)
      changeset = SessionMetadata.changeset(%SessionMetadata{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).session_date
    end

    test "requires original_file_path" do
      attrs = Map.delete(@valid_attrs, :original_file_path)
      changeset = SessionMetadata.changeset(%SessionMetadata{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).original_file_path
    end

    test "requires compression_level" do
      attrs = Map.delete(@valid_attrs, :compression_level)
      changeset = SessionMetadata.changeset(%SessionMetadata{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).compression_level
    end

    test "validates compression_level range (1-4)" do
      invalid_levels = [0, 5, -1, 10]

      for level <- invalid_levels do
        attrs = Map.put(@valid_attrs, :compression_level, level)
        changeset = SessionMetadata.changeset(%SessionMetadata{}, attrs)

        refute changeset.valid?
        assert "must be greater than or equal to 1" in errors_on(changeset).compression_level or
                 "must be less than or equal to 4" in errors_on(changeset).compression_level
      end
    end

    test "validates quality_score range (0-100)" do
      # Valid scores
      for score <- [0, 50, 100] do
        attrs = Map.put(@valid_attrs, :quality_score, score)
        changeset = SessionMetadata.changeset(%SessionMetadata{}, attrs)

        assert changeset.valid?
      end

      # Invalid scores
      for score <- [-1, 101, 200] do
        attrs = Map.put(@valid_attrs, :quality_score, score)
        changeset = SessionMetadata.changeset(%SessionMetadata{}, attrs)

        refute changeset.valid?
      end
    end

    test "validates compression_ratio is positive" do
      # Valid ratios
      attrs = Map.put(@valid_attrs, :compression_ratio, 3.5)
      changeset = SessionMetadata.changeset(%SessionMetadata{}, attrs)
      assert changeset.valid?

      # Invalid ratios
      invalid_ratios = [0.0, -1.0, -10.5]

      for ratio <- invalid_ratios do
        attrs = Map.put(@valid_attrs, :compression_ratio, ratio)
        changeset = SessionMetadata.changeset(%SessionMetadata{}, attrs)

        refute changeset.valid?
      end
    end

    test "allows nil for optional fields" do
      attrs = %{
        session_date: ~D[2025-11-17],
        original_file_path: ".claude/session-context/2025-11-17-test.md",
        compression_level: 1,
        compressed_file_path: nil,
        ir_file_path: nil,
        pvm_file_path: nil,
        compression_ratio: nil,
        quality_score: nil
      }

      changeset = SessionMetadata.changeset(%SessionMetadata{}, attrs)
      assert changeset.valid?
    end

    test "validates file paths are non-empty strings" do
      # Empty string should fail
      attrs = Map.put(@valid_attrs, :original_file_path, "")
      changeset = SessionMetadata.changeset(%SessionMetadata{}, attrs)
      refute changeset.valid?

      # Whitespace-only should fail
      attrs = Map.put(@valid_attrs, :original_file_path, "   ")
      changeset = SessionMetadata.changeset(%SessionMetadata{}, attrs)
      refute changeset.valid?
    end

    test "sets default values" do
      changeset =
        SessionMetadata.changeset(%SessionMetadata{}, %{
          session_date: ~D[2025-11-17],
          original_file_path: ".claude/session-context/test.md",
          compression_level: 1
        })

      assert changeset.valid?
      # Defaults are set on the struct, not in the changeset
      session = apply_changes(changeset)
      assert session.tags == []
      assert session.metadata == %{}
    end
  end

  describe "update_compression_changeset/2" do
    setup do
      {:ok, session} =
        %SessionMetadata{}
        |> SessionMetadata.changeset(@valid_attrs)
        |> Repo.insert()

      {:ok, session: session}
    end

    test "allows promoting to higher compression level", %{session: session} do
      changeset =
        SessionMetadata.update_compression_changeset(session, %{
          compression_level: 2,
          compressed_file_path: ".claude/session-context/compressed/test.json"
        })

      assert changeset.valid?
      assert get_change(changeset, :compression_level) == 2
    end

    test "prevents decreasing compression level", %{session: session} do
      # First promote to level 2
      {:ok, session} =
        SessionMetadata.update_compression_changeset(session, %{
          compression_level: 2,
          compressed_file_path: ".claude/session-context/compressed/test.json"
        })
        |> Repo.update()

      # Try to demote to level 1
      changeset =
        SessionMetadata.update_compression_changeset(session, %{
          compression_level: 1
        })

      refute changeset.valid?
      assert "cannot decrease compression level" in errors_on(changeset).compression_level
    end

    test "validates compression_ratio is positive", %{session: session} do
      changeset =
        SessionMetadata.update_compression_changeset(session, %{
          compression_level: 2,
          compression_ratio: -1.0
        })

      refute changeset.valid?
    end

    test "allows nil compression_ratio", %{session: session} do
      changeset =
        SessionMetadata.update_compression_changeset(session, %{
          compression_level: 2,
          compression_ratio: nil
        })

      assert changeset.valid?
    end
  end

  describe "database constraints" do
    test "enforces unique constraint on original_file_path" do
      # Insert first session
      {:ok, _session1} =
        %SessionMetadata{}
        |> SessionMetadata.changeset(@valid_attrs)
        |> Repo.insert()

      # Try to insert duplicate
      assert {:error, changeset} =
               %SessionMetadata{}
               |> SessionMetadata.changeset(@valid_attrs)
               |> Repo.insert()

      assert "has already been taken" in errors_on(changeset).original_file_path
    end

    test "enforces compression_level check constraint" do
      attrs = Map.put(@valid_attrs, :compression_level, 5)

      assert_raise Ecto.ConstraintError, fn ->
        %SessionMetadata{}
        |> SessionMetadata.changeset(attrs)
        |> Repo.insert!(skip_all_validations: true)
      end
    end

    test "enforces quality_score check constraint" do
      attrs = Map.put(@valid_attrs, :quality_score, 150)

      assert_raise Ecto.ConstraintError, fn ->
        %SessionMetadata{}
        |> SessionMetadata.changeset(attrs)
        |> Repo.insert!(skip_all_validations: true)
      end
    end
  end

  describe "type specification" do
    test "session metadata has correct type" do
      session = %SessionMetadata{
        id: Ecto.UUID.generate(),
        session_date: ~D[2025-11-17],
        original_file_path: "test.md",
        compression_level: 1,
        tags: ["test"],
        metadata: %{}
      }

      # This is a compile-time check via dialyzer
      assert %SessionMetadata{} = session
    end
  end
end
