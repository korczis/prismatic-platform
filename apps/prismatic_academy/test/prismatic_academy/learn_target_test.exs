defmodule PrismaticAcademy.LearnTargetTest do
  use ExUnit.Case, async: true

  alias PrismaticAcademy.LearnTarget

  @valid_types [:glossary, :case, :lab, :prompt, :api_endpoint, :concept, :pattern, :algorithm]

  describe "new/2" do
    test "creates target with glossary type" do
      target = LearnTarget.new(:glossary, "bifurkation")
      assert %LearnTarget{type: :glossary, slug: "bifurkation", mode: :auto} = target
    end

    test "creates target with case type" do
      target = LearnTarget.new(:case, "osint-signal")
      assert %LearnTarget{type: :case, slug: "osint-signal", mode: :auto} = target
    end

    test "creates target with lab type" do
      target = LearnTarget.new(:lab, "sql-injection")
      assert %LearnTarget{type: :lab, slug: "sql-injection", mode: :auto} = target
    end

    test "creates target with prompt type" do
      target = LearnTarget.new(:prompt, "chain-of-thought")
      assert %LearnTarget{type: :prompt, slug: "chain-of-thought", mode: :auto} = target
    end

    test "creates target with api_endpoint type" do
      target = LearnTarget.new(:api_endpoint, "perimeter-discover")
      assert %LearnTarget{type: :api_endpoint, slug: "perimeter-discover", mode: :auto} = target
    end

    test "creates target with concept type" do
      target = LearnTarget.new(:concept, "epistemic-uncertainty")
      assert %LearnTarget{type: :concept, slug: "epistemic-uncertainty", mode: :auto} = target
    end

    test "creates target with pattern type" do
      target = LearnTarget.new(:pattern, "evidence-synthesis")
      assert %LearnTarget{type: :pattern, slug: "evidence-synthesis", mode: :auto} = target
    end

    test "creates target with algorithm type" do
      target = LearnTarget.new(:algorithm, "dijkstra")
      assert %LearnTarget{type: :algorithm, slug: "dijkstra", mode: :auto} = target
    end

    test "all 8 valid types produce valid targets" do
      for type <- @valid_types do
        target = LearnTarget.new(type, "test-slug")
        assert %LearnTarget{type: ^type, slug: "test-slug"} = target
      end
    end

    test "defaults mode to :auto" do
      target = LearnTarget.new(:glossary, "test")
      assert target.mode == :auto
    end

    test "defaults context to empty map" do
      target = LearnTarget.new(:glossary, "test")
      assert target.context == %{}
    end

    test "defaults metadata to empty map" do
      target = LearnTarget.new(:glossary, "test")
      assert target.metadata == %{}
    end

    test "raises FunctionClauseError for invalid type" do
      assert_raise FunctionClauseError, fn ->
        LearnTarget.new(:invalid_type, "slug")
      end
    end

    test "raises FunctionClauseError for non-binary slug" do
      assert_raise FunctionClauseError, fn ->
        LearnTarget.new(:glossary, 123)
      end
    end

    test "raises FunctionClauseError for nil slug" do
      assert_raise FunctionClauseError, fn ->
        LearnTarget.new(:glossary, nil)
      end
    end

    test "accepts empty string as slug" do
      target = LearnTarget.new(:glossary, "")
      assert target.slug == ""
    end
  end

  describe "new/3 with options" do
    test "sets mode from opts" do
      target = LearnTarget.new(:glossary, "test", mode: :labs)
      assert target.mode == :labs
    end

    test "sets mode to :academy" do
      target = LearnTarget.new(:glossary, "test", mode: :academy)
      assert target.mode == :academy
    end

    test "sets mode to :both" do
      target = LearnTarget.new(:glossary, "test", mode: :both)
      assert target.mode == :both
    end

    test "sets context from opts" do
      ctx = %{user_id: "user123", session: "abc"}
      target = LearnTarget.new(:glossary, "test", context: ctx)
      assert target.context == ctx
    end

    test "sets metadata from opts" do
      meta = %{source: "promo", version: 2}
      target = LearnTarget.new(:glossary, "test", metadata: meta)
      assert target.metadata == meta
    end

    test "accepts all options simultaneously" do
      target =
        LearnTarget.new(:lab, "exercise-1",
          mode: :labs,
          context: %{env: "staging"},
          metadata: %{priority: :high}
        )

      assert target.type == :lab
      assert target.slug == "exercise-1"
      assert target.mode == :labs
      assert target.context == %{env: "staging"}
      assert target.metadata == %{priority: :high}
    end

    test "ignores unknown options" do
      target = LearnTarget.new(:glossary, "test", unknown_opt: "value")
      assert %LearnTarget{type: :glossary, slug: "test"} = target
    end
  end

  describe "resolve_mode/1" do
    test "returns target unchanged when mode is not :auto" do
      target = LearnTarget.new(:glossary, "test", mode: :academy)
      assert {:ok, ^target} = LearnTarget.resolve_mode(target)
    end

    test "returns target unchanged when mode is :labs" do
      target = LearnTarget.new(:lab, "test", mode: :labs)
      assert {:ok, ^target} = LearnTarget.resolve_mode(target)
    end

    test "returns target unchanged when mode is :both" do
      target = LearnTarget.new(:case, "test", mode: :both)
      assert {:ok, ^target} = LearnTarget.resolve_mode(target)
    end

    test "resolves glossary type to :academy (has academy, no labs)" do
      target = LearnTarget.new(:glossary, "test")
      assert {:ok, resolved} = LearnTarget.resolve_mode(target)
      assert resolved.mode == :academy
    end

    test "resolves concept type to :academy" do
      target = LearnTarget.new(:concept, "test")
      assert {:ok, resolved} = LearnTarget.resolve_mode(target)
      assert resolved.mode == :academy
    end

    test "resolves pattern type to :academy" do
      target = LearnTarget.new(:pattern, "test")
      assert {:ok, resolved} = LearnTarget.resolve_mode(target)
      assert resolved.mode == :academy
    end

    test "resolves algorithm type to :academy" do
      target = LearnTarget.new(:algorithm, "test")
      assert {:ok, resolved} = LearnTarget.resolve_mode(target)
      assert resolved.mode == :academy
    end

    test "resolves lab type to :labs (has labs, no academy)" do
      target = LearnTarget.new(:lab, "test")
      assert {:ok, resolved} = LearnTarget.resolve_mode(target)
      assert resolved.mode == :labs
    end

    test "resolves api_endpoint type to :labs" do
      target = LearnTarget.new(:api_endpoint, "test")
      assert {:ok, resolved} = LearnTarget.resolve_mode(target)
      assert resolved.mode == :labs
    end

    test "resolves case type to :both (has both academy and labs)" do
      target = LearnTarget.new(:case, "test")
      assert {:ok, resolved} = LearnTarget.resolve_mode(target)
      assert resolved.mode == :both
    end

    test "resolves prompt type to :both (has both academy and labs)" do
      target = LearnTarget.new(:prompt, "test")
      assert {:ok, resolved} = LearnTarget.resolve_mode(target)
      assert resolved.mode == :both
    end

    test "preserves all other fields after resolution" do
      target = LearnTarget.new(:glossary, "my-slug", context: %{foo: "bar"})
      assert {:ok, resolved} = LearnTarget.resolve_mode(target)
      assert resolved.type == :glossary
      assert resolved.slug == "my-slug"
      assert resolved.context == %{foo: "bar"}
    end
  end

  describe "encode/1" do
    test "returns a binary string" do
      target = LearnTarget.new(:glossary, "test")
      encoded = LearnTarget.encode(target)
      assert is_binary(encoded)
    end

    test "returns valid Base64 URL-safe string" do
      target = LearnTarget.new(:glossary, "test")
      encoded = LearnTarget.encode(target)
      assert {:ok, _} = Base.url_decode64(encoded, padding: false)
    end

    test "encodes type, slug, mode, and context" do
      target = LearnTarget.new(:lab, "exercise", mode: :labs, context: %{level: 1})
      encoded = LearnTarget.encode(target)
      {:ok, json} = Base.url_decode64(encoded, padding: false)
      {:ok, data} = Jason.decode(json)

      assert data["type"] == "lab"
      assert data["slug"] == "exercise"
      assert data["mode"] == "labs"
      assert data["context"] == %{"level" => 1}
    end

    test "different targets produce different encodings" do
      t1 = LearnTarget.new(:glossary, "one")
      t2 = LearnTarget.new(:glossary, "two")
      assert LearnTarget.encode(t1) != LearnTarget.encode(t2)
    end
  end

  describe "decode/1" do
    test "round-trips through encode/decode" do
      target = LearnTarget.new(:glossary, "test")
      encoded = LearnTarget.encode(target)
      assert {:ok, decoded} = LearnTarget.decode(encoded)
      assert decoded.type == :glossary
      assert decoded.slug == "test"
      assert decoded.mode == :auto
    end

    test "round-trips all valid types" do
      for type <- @valid_types do
        target = LearnTarget.new(type, "slug-#{type}")
        encoded = LearnTarget.encode(target)
        assert {:ok, decoded} = LearnTarget.decode(encoded)
        assert decoded.type == type
        assert decoded.slug == "slug-#{type}"
      end
    end

    test "preserves mode through round-trip" do
      target = LearnTarget.new(:lab, "test", mode: :labs)
      encoded = LearnTarget.encode(target)
      assert {:ok, decoded} = LearnTarget.decode(encoded)
      assert decoded.mode == :labs
    end

    test "preserves context through round-trip" do
      target = LearnTarget.new(:glossary, "test", context: %{user: "alice"})
      encoded = LearnTarget.encode(target)
      assert {:ok, decoded} = LearnTarget.decode(encoded)
      assert decoded.context == %{"user" => "alice"}
    end

    test "returns error for invalid Base64 input" do
      assert {:error, :invalid_encoding} = LearnTarget.decode("not-valid-base64!!!")
    end

    test "returns error for valid Base64 but invalid JSON" do
      invalid = Base.url_encode64("not json", padding: false)
      assert {:error, :invalid_encoding} = LearnTarget.decode(invalid)
    end

    test "returns error for valid JSON but invalid type" do
      json = Jason.encode!(%{type: "nonexistent_type", slug: "test", mode: "auto"})
      encoded = Base.url_encode64(json, padding: false)
      assert {:error, :invalid_encoding} = LearnTarget.decode(encoded)
    end

    test "returns error for valid JSON with missing type" do
      json = Jason.encode!(%{slug: "test", mode: "auto"})
      encoded = Base.url_encode64(json, padding: false)
      assert {:error, :invalid_encoding} = LearnTarget.decode(encoded)
    end

    test "defaults slug to empty string when missing from encoded data" do
      json = Jason.encode!(%{type: "glossary", mode: "auto"})
      encoded = Base.url_encode64(json, padding: false)
      assert {:ok, decoded} = LearnTarget.decode(encoded)
      assert decoded.slug == ""
    end

    test "defaults context to empty map when missing from encoded data" do
      json = Jason.encode!(%{type: "glossary", slug: "test", mode: "auto"})
      encoded = Base.url_encode64(json, padding: false)
      assert {:ok, decoded} = LearnTarget.decode(encoded)
      assert decoded.context == %{}
    end

    test "defaults mode to :auto for unknown mode values" do
      json = Jason.encode!(%{type: "glossary", slug: "test", mode: "unknown_mode"})
      encoded = Base.url_encode64(json, padding: false)
      assert {:ok, decoded} = LearnTarget.decode(encoded)
      assert decoded.mode == :auto
    end
  end

  describe "to_path/1" do
    test "builds correct path for glossary" do
      target = LearnTarget.new(:glossary, "risk-scoring")
      assert LearnTarget.to_path(target) == "/learn/glossary/risk-scoring"
    end

    test "builds correct path for all types" do
      for type <- @valid_types do
        target = LearnTarget.new(type, "my-slug")
        assert LearnTarget.to_path(target) == "/learn/#{type}/my-slug"
      end
    end

    test "handles empty slug" do
      target = LearnTarget.new(:glossary, "")
      assert LearnTarget.to_path(target) == "/learn/glossary/"
    end

    test "handles slug with special characters" do
      target = LearnTarget.new(:glossary, "risk-scoring-v2.0")
      assert LearnTarget.to_path(target) == "/learn/glossary/risk-scoring-v2.0"
    end
  end

  describe "valid_types/0" do
    test "returns all 8 types" do
      types = LearnTarget.valid_types()
      assert length(types) == 8
    end

    test "contains all expected types" do
      types = LearnTarget.valid_types()

      for type <- @valid_types do
        assert type in types, "Expected #{inspect(type)} to be in valid_types"
      end
    end

    test "returns a list of atoms" do
      types = LearnTarget.valid_types()
      assert Enum.all?(types, &is_atom/1)
    end
  end

  describe "struct fields" do
    test "enforces :type and :slug as required keys" do
      assert_raise ArgumentError, fn ->
        struct!(LearnTarget, %{})
      end
    end

    test "struct has all expected fields" do
      target = LearnTarget.new(:glossary, "test")
      assert Map.has_key?(target, :type)
      assert Map.has_key?(target, :slug)
      assert Map.has_key?(target, :mode)
      assert Map.has_key?(target, :context)
      assert Map.has_key?(target, :metadata)
    end
  end

  describe "generate_ai_content/1" do
    test "delegates to AIContentGenerator and returns ok tuple" do
      target = LearnTarget.new(:glossary, "risk-scoring")
      assert {:ok, result} = LearnTarget.generate_ai_content(target)
      assert is_binary(result.title)
      assert is_binary(result.content)
      assert is_map(result.metadata)
    end

    test "returns content with correct metadata target_type" do
      target = LearnTarget.new(:pattern, "evidence-synthesis")
      assert {:ok, result} = LearnTarget.generate_ai_content(target)
      assert result.metadata.target_type == :pattern
      assert result.metadata.slug == "evidence-synthesis"
    end
  end

  describe "generate_ai_content/2 with options" do
    test "accepts user_level option" do
      target = LearnTarget.new(:glossary, "test")
      assert {:ok, result} = LearnTarget.generate_ai_content(target, user_level: :beginner)
      assert result.metadata.user_level == :beginner
    end

    test "accepts format option" do
      target = LearnTarget.new(:glossary, "test")
      assert {:ok, result} = LearnTarget.generate_ai_content(target, format: :reference)
      assert result.metadata.format == :reference
    end

    test "accepts context option" do
      target = LearnTarget.new(:glossary, "test")
      assert {:ok, _result} = LearnTarget.generate_ai_content(target, context: %{depth: "deep"})
    end

    test "defaults to intermediate level and tutorial format" do
      target = LearnTarget.new(:glossary, "test")
      assert {:ok, result} = LearnTarget.generate_ai_content(target)
      assert result.metadata.user_level == :intermediate
      assert result.metadata.format == :tutorial
    end
  end
end
