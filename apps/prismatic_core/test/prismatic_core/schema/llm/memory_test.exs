defmodule PrismaticCore.Schema.LLM.MemoryTest do
  use ExUnit.Case, async: true

  alias PrismaticCore.Schema.LLM.Memory

  @valid_attrs %{
    agent_id: Ecto.UUID.generate(),
    memory_type: :short,
    content: "Test memory content"
  }

  describe "changeset/2" do
    test "creates valid changeset with valid attributes" do
      changeset = Memory.changeset(%Memory{}, @valid_attrs)
      assert changeset.valid?
    end

    test "requires agent_id, memory_type, and content" do
      changeset = Memory.changeset(%Memory{}, %{})
      refute changeset.valid?
      errors = errors_on(changeset)
      assert errors[:agent_id]
      assert errors[:memory_type]
      assert errors[:content]
    end

    test "validates content length" do
      # Too short
      changeset = Memory.changeset(%Memory{}, %{@valid_attrs | content: ""})
      refute changeset.valid?

      # Too long (> 10000 chars)
      long_content = String.duplicate("a", 10_001)
      changeset = Memory.changeset(%Memory{}, %{@valid_attrs | content: long_content})
      refute changeset.valid?
    end

    test "validates score range" do
      # Valid range
      changeset = Memory.changeset(%Memory{}, Map.put(@valid_attrs, :score, 0.5))
      assert changeset.valid?

      # Too low
      changeset = Memory.changeset(%Memory{}, Map.put(@valid_attrs, :score, -0.1))
      refute changeset.valid?

      # Too high
      changeset = Memory.changeset(%Memory{}, Map.put(@valid_attrs, :score, 1.1))
      refute changeset.valid?
    end

    test "validates embedding is list of floats" do
      # Valid embedding
      changeset = Memory.changeset(%Memory{}, Map.put(@valid_attrs, :embedding, [0.1, 0.2, 0.3]))
      assert changeset.valid?

      # Integers are coerced to floats by Ecto
      changeset = Memory.changeset(%Memory{}, Map.put(@valid_attrs, :embedding, [1, 2, 3]))
      assert changeset.valid?

      # Invalid - empty list
      changeset = Memory.changeset(%Memory{}, Map.put(@valid_attrs, :embedding, []))
      refute changeset.valid?

      # Invalid - not a list
      changeset = Memory.changeset(%Memory{}, Map.put(@valid_attrs, :embedding, "invalid"))
      refute changeset.valid?
    end

    test "validates metadata is a map" do
      changeset = Memory.changeset(%Memory{}, Map.put(@valid_attrs, :metadata, "invalid"))
      refute changeset.valid?
    end

    test "sets expiration for short-term memories" do
      changeset = Memory.changeset(%Memory{}, %{@valid_attrs | memory_type: :short})
      assert Ecto.Changeset.get_field(changeset, :expires_at) != nil
    end
  end

  describe "score_changeset/2" do
    test "updates score" do
      memory = %Memory{score: 0.5}
      changeset = Memory.score_changeset(memory, 0.8)
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :score) == 0.8
    end

    test "validates score range" do
      memory = %Memory{score: 0.5}

      # Too low
      changeset = Memory.score_changeset(memory, -0.1)
      refute changeset.valid?

      # Too high
      changeset = Memory.score_changeset(memory, 1.1)
      refute changeset.valid?
    end
  end

  describe "create_short_term/4" do
    test "creates short-term memory changeset" do
      agent_id = Ecto.UUID.generate()
      session_id = "session-123"
      content = "Test content"

      changeset = Memory.create_short_term(agent_id, session_id, content)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :memory_type) == :short
      assert Ecto.Changeset.get_field(changeset, :session_id) == session_id
      assert Ecto.Changeset.get_field(changeset, :score) == 0.5
    end

    test "accepts options" do
      agent_id = Ecto.UUID.generate()
      changeset = Memory.create_short_term(agent_id, "session", "content",
        score: 0.9,
        metadata: %{tag: "important"}
      )
      assert Ecto.Changeset.get_field(changeset, :score) == 0.9
      assert Ecto.Changeset.get_field(changeset, :metadata) == %{tag: "important"}
    end
  end

  describe "create_long_term/3" do
    test "creates long-term memory changeset" do
      agent_id = Ecto.UUID.generate()
      content = "Long-term memory content"

      changeset = Memory.create_long_term(agent_id, content)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :memory_type) == :long
      assert Ecto.Changeset.get_field(changeset, :score) == 0.7
    end

    test "accepts options" do
      agent_id = Ecto.UUID.generate()
      changeset = Memory.create_long_term(agent_id, "content",
        score: 0.95,
        metadata: %{source: "training"}
      )
      assert Ecto.Changeset.get_field(changeset, :score) == 0.95
    end
  end

  describe "create_vector/4" do
    test "creates vector memory changeset" do
      agent_id = Ecto.UUID.generate()
      content = "Vector content"
      embedding = [0.1, 0.2, 0.3]

      changeset = Memory.create_vector(agent_id, content, embedding)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :memory_type) == :vector
      assert Ecto.Changeset.get_field(changeset, :embedding) == embedding
      assert Ecto.Changeset.get_field(changeset, :score) == 0.8
    end
  end

  describe "create_episodic/4" do
    test "creates episodic memory changeset" do
      agent_id = Ecto.UUID.generate()
      session_id = "session-123"
      content = "Episode content"

      changeset = Memory.create_episodic(agent_id, session_id, content)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :memory_type) == :episodic
      assert Ecto.Changeset.get_field(changeset, :score) == 0.6
      assert Ecto.Changeset.get_field(changeset, :expires_at) != nil
    end

    test "accepts custom TTL" do
      agent_id = Ecto.UUID.generate()
      changeset = Memory.create_episodic(agent_id, "session", "content", ttl_hours: 48)
      expires_at = Ecto.Changeset.get_field(changeset, :expires_at)
      # Should expire roughly 48 hours from now
      assert DateTime.diff(expires_at, DateTime.utc_now(), :hour) in 47..49
    end
  end

  describe "calculate_similarity/2" do
    test "calculates cosine similarity" do
      embedding1 = [1.0, 0.0, 0.0]
      embedding2 = [1.0, 0.0, 0.0]
      assert Memory.calculate_similarity(embedding1, embedding2) == 1.0
    end

    test "returns 0 for orthogonal vectors" do
      embedding1 = [1.0, 0.0, 0.0]
      embedding2 = [0.0, 1.0, 0.0]
      assert Memory.calculate_similarity(embedding1, embedding2) == 0.0
    end

    test "returns 0 for different length embeddings" do
      embedding1 = [1.0, 0.0]
      embedding2 = [1.0, 0.0, 0.0]
      assert Memory.calculate_similarity(embedding1, embedding2) == 0.0
    end

    test "returns 0 for zero magnitude vectors" do
      embedding1 = [0.0, 0.0, 0.0]
      embedding2 = [1.0, 0.0, 0.0]
      assert Memory.calculate_similarity(embedding1, embedding2) == 0.0
    end

    test "handles partial similarity" do
      embedding1 = [1.0, 0.0, 0.0]
      embedding2 = [1.0, 1.0, 0.0]
      similarity = Memory.calculate_similarity(embedding1, embedding2)
      # Should be between 0 and 1
      assert similarity > 0.0 and similarity < 1.0
    end
  end

  describe "expired?/1" do
    test "returns false for no expiration" do
      memory = %Memory{expires_at: nil}
      refute Memory.expired?(memory)
    end

    test "returns false for future expiration" do
      future = DateTime.utc_now() |> DateTime.add(1, :hour)
      memory = %Memory{expires_at: future}
      refute Memory.expired?(memory)
    end

    test "returns true for past expiration" do
      past = DateTime.utc_now() |> DateTime.add(-1, :hour)
      memory = %Memory{expires_at: past}
      assert Memory.expired?(memory)
    end
  end

  describe "default_ttl/1" do
    test "returns correct TTL for each memory type" do
      assert Memory.default_ttl(:short) == 1
      assert Memory.default_ttl(:long) == nil
      assert Memory.default_ttl(:vector) == nil
      assert Memory.default_ttl(:episodic) == 24
    end
  end

  # Helper to extract errors from changeset
  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
  end
end
