defmodule PrismaticConversations.RawBlobTest do
  use ExUnit.Case, async: true

  alias PrismaticConversations.RawBlob

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{sha256: String.duplicate("a", 64), byte_size: 1024}

      changeset = RawBlob.changeset(%RawBlob{}, attrs)
      assert changeset.valid?
    end

    test "invalid without sha256" do
      changeset = RawBlob.changeset(%RawBlob{}, %{byte_size: 1})
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).sha256
    end

    test "invalid without byte_size" do
      changeset = RawBlob.changeset(%RawBlob{}, %{sha256: String.duplicate("a", 64)})
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).byte_size
    end

    test "rejects sha256 that is not 64 lowercase hex chars" do
      attrs = %{sha256: "not-a-valid-hash", byte_size: 1}

      changeset = RawBlob.changeset(%RawBlob{}, attrs)
      refute changeset.valid?
      assert "must be a lowercase hex sha256" in errors_on(changeset).sha256
    end

    test "rejects uppercase hex sha256" do
      attrs = %{sha256: String.duplicate("A", 64), byte_size: 1}

      changeset = RawBlob.changeset(%RawBlob{}, attrs)
      refute changeset.valid?
    end

    test "rejects negative byte_size" do
      attrs = %{sha256: String.duplicate("a", 64), byte_size: -1}

      changeset = RawBlob.changeset(%RawBlob{}, attrs)
      refute changeset.valid?
      assert "must be greater than or equal to 0" in errors_on(changeset).byte_size
    end

    test "accepts zero byte_size (empty file)" do
      attrs = %{sha256: String.duplicate("a", 64), byte_size: 0}

      changeset = RawBlob.changeset(%RawBlob{}, attrs)
      assert changeset.valid?
    end
  end

  describe "compute_sha256/1" do
    test "returns hex-encoded SHA256" do
      hash = RawBlob.compute_sha256("hello world")
      assert is_binary(hash)
      assert String.match?(hash, ~r/^[a-f0-9]{64}$/)
    end

    test "matches known SHA256 of an empty binary" do
      assert RawBlob.compute_sha256("") ==
               "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
    end

    test "same content produces same hash" do
      assert RawBlob.compute_sha256("abc") == RawBlob.compute_sha256("abc")
    end

    test "different content produces different hash" do
      refute RawBlob.compute_sha256("abc") == RawBlob.compute_sha256("abd")
    end
  end

  describe "relative_path/1" do
    test "shards by first 4 hex chars into aa/bb directories" do
      sha = "ab" <> "cd" <> String.duplicate("0", 60)
      assert RawBlob.relative_path(sha) == Path.join(["sha256", "ab", "cd", sha])
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
