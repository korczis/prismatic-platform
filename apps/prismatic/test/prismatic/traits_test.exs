defmodule Prismatic.TraitsTest do
  use ExUnit.Case, async: true
  use PropCheck
  doctest Prismatic.Traits

  alias Prismatic.Traits
  alias Prismatic.Traits.Trait

  describe "create_trait/1 - success cases" do
    test "creates trait with all atom key fields" do
      attrs = %{
        name: "Test Trait",
        slug: "test-trait",
        category: "test",
        description: "A test trait",
        metadata: %{custom: "value"}
      }

      assert {:ok, %Trait{} = trait} = Traits.create_trait(attrs)

      assert trait.name == "Test Trait"
      assert trait.slug == "test-trait"
      assert trait.category == "test"
      assert trait.description == "A test trait"
      assert trait.metadata == %{custom: "value"}
      assert is_binary(trait.id)
      assert %DateTime{} = trait.inserted_at
      assert %DateTime{} = trait.updated_at
      assert trait.active == true
      assert trait.version == "1.0"
    end

    test "creates trait with all string key fields" do
      attrs = %{
        "name" => "String Keys Trait",
        "slug" => "string-keys",
        "category" => "test",
        "description" => "Using string keys",
        "metadata" => %{"key" => "value"}
      }

      assert {:ok, %Trait{} = trait} = Traits.create_trait(attrs)

      assert trait.name == "String Keys Trait"
      assert trait.slug == "string-keys"
      assert trait.category == "test"
    end

    test "creates trait with mixed atom and string keys" do
      attrs = %{
        "name" => "Mixed Keys",
        "category" => "test",
        slug: "mixed"
      }

      assert {:ok, %Trait{} = trait} = Traits.create_trait(attrs)

      assert trait.name == "Mixed Keys"
      assert trait.slug == "mixed"
    end

    test "creates trait with only required fields (name)" do
      attrs = %{name: "Minimal Trait"}

      assert {:ok, %Trait{} = trait} = Traits.create_trait(attrs)

      assert trait.name == "Minimal Trait"
      assert is_nil(trait.slug)
      assert is_nil(trait.category)
      assert is_nil(trait.description)
      assert trait.metadata == %{}
      assert trait.active == true
    end

    test "generates UUID for id" do
      attrs = %{name: "UUID Test"}

      assert {:ok, %Trait{} = trait} = Traits.create_trait(attrs)

      assert String.length(trait.id) == 36

      assert String.match?(
               trait.id,
               ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/
             )
    end

    test "sets timestamps" do
      before = DateTime.utc_now()
      {:ok, trait} = Traits.create_trait(%{name: "Timestamp Test"})
      after_time = DateTime.utc_now()

      assert DateTime.compare(trait.inserted_at, before) in [:gt, :eq]
      assert DateTime.compare(trait.inserted_at, after_time) in [:lt, :eq]
      assert DateTime.compare(trait.updated_at, before) in [:gt, :eq]
      assert DateTime.compare(trait.updated_at, after_time) in [:lt, :eq]
    end

    test "respects custom version" do
      attrs = %{name: "Custom Version", version: "2.0"}

      assert {:ok, trait} = Traits.create_trait(attrs)

      assert trait.version == "2.0"
    end

    test "respects custom active flag (true)" do
      attrs = %{name: "Active True", active: true}

      assert {:ok, trait} = Traits.create_trait(attrs)

      assert trait.active == true
    end

    test "respects custom active flag (false)" do
      attrs = %{name: "Active False", active: false}

      assert {:ok, trait} = Traits.create_trait(attrs)

      assert trait.active == false
    end

    test "handles complex metadata" do
      metadata = %{
        tags: ["tag1", "tag2"],
        nested: %{level: 2, data: [1, 2, 3]},
        config: %{enabled: true, threshold: 0.75}
      }

      attrs = %{name: "Complex Metadata", metadata: metadata}

      assert {:ok, trait} = Traits.create_trait(attrs)

      assert trait.metadata == metadata
    end
  end

  describe "create_trait/1 - validation errors" do
    test "returns error when name is missing (atom keys)" do
      attrs = %{slug: "no-name", category: "test"}

      assert {:error, %Ecto.Changeset{} = changeset} = Traits.create_trait(attrs)

      assert changeset.valid? == false
      assert {:name, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "returns error when name is missing (string keys)" do
      attrs = %{"slug" => "no-name", "category" => "test"}

      assert {:error, %Ecto.Changeset{} = changeset} = Traits.create_trait(attrs)

      assert changeset.valid? == false
      assert {:name, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "returns error when name is nil" do
      attrs = %{name: nil, category: "test"}

      assert {:error, %Ecto.Changeset{} = changeset} = Traits.create_trait(attrs)

      assert {:name, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "returns error when name is empty string" do
      attrs = %{name: "", category: "test"}

      assert {:error, %Ecto.Changeset{} = changeset} = Traits.create_trait(attrs)

      assert {:name, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "returns error when name is only whitespace" do
      attrs = %{name: "   ", category: "test"}

      assert {:error, %Ecto.Changeset{} = changeset} = Traits.create_trait(attrs)

      assert {:name, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "returns error when name is too short (< 2 characters)" do
      attrs = %{name: "A"}

      assert {:error, %Ecto.Changeset{} = changeset} = Traits.create_trait(attrs)

      assert {:name, {msg, opts}} = List.keyfind(changeset.errors, :name, 0)
      assert msg == "should be at least %{count} character(s)"
      assert opts[:count] == 2
      assert opts[:validation] == :length
      assert opts[:kind] == :min
    end

    test "accepts name with exactly 2 characters" do
      attrs = %{name: "AB"}

      assert {:ok, trait} = Traits.create_trait(attrs)

      assert trait.name == "AB"
    end

    test "accepts long name" do
      long_name = String.duplicate("A", 1000)
      attrs = %{name: long_name}

      assert {:ok, trait} = Traits.create_trait(attrs)

      assert trait.name == long_name
    end
  end

  describe "create_trait/1 - edge cases" do
    test "handles unicode characters in name" do
      attrs = %{name: "Unicode Trait 你好 🚀"}

      assert {:ok, trait} = Traits.create_trait(attrs)

      assert trait.name == "Unicode Trait 你好 🚀"
    end

    test "handles special characters in name" do
      attrs = %{name: "Special! @#$%^&*()"}

      assert {:ok, trait} = Traits.create_trait(attrs)

      assert trait.name == "Special! @#$%^&*()"
    end

    test "preserves whitespace in name" do
      attrs = %{name: "  Spaces  Around  "}

      assert {:ok, trait} = Traits.create_trait(attrs)

      # Note: Validation checks trimmed length, but original is preserved
      assert trait.name == "  Spaces  Around  "
    end

    test "handles empty metadata" do
      attrs = %{name: "Empty Meta", metadata: %{}}

      assert {:ok, trait} = Traits.create_trait(attrs)

      assert trait.metadata == %{}
    end

    test "handles nil optional fields" do
      attrs = %{
        name: "Nil Fields",
        slug: nil,
        category: nil,
        description: nil
      }

      assert {:ok, trait} = Traits.create_trait(attrs)

      assert is_nil(trait.slug)
      assert is_nil(trait.category)
      assert is_nil(trait.description)
    end
  end

  describe "create_trait/1 - property-based tests" do
    property "always generates unique IDs for valid names" do
      forall name <- utf8() do
        name_str = to_string(name)

        if String.length(name_str) >= 2 do
          {:ok, trait1} = Traits.create_trait(%{name: name_str})
          {:ok, trait2} = Traits.create_trait(%{name: name_str})

          trait1.id != trait2.id
        else
          true
        end
      end
    end

    property "always sets active to true by default" do
      forall name <- utf8() do
        name_str = to_string(name)

        if String.length(name_str) >= 2 do
          {:ok, trait} = Traits.create_trait(%{name: name_str})

          trait.active == true
        else
          true
        end
      end
    end

    property "always sets version to 1.0 by default" do
      forall name <- utf8() do
        name_str = to_string(name)

        if String.length(name_str) >= 2 do
          {:ok, trait} = Traits.create_trait(%{name: name_str})

          trait.version == "1.0"
        else
          true
        end
      end
    end

    property "rejects names shorter than 2 characters" do
      forall short_name <- utf8() do
        name_str = to_string(short_name)

        if String.length(name_str) < 2 and name_str != "" do
          case Traits.create_trait(%{name: name_str}) do
            {:error, %Ecto.Changeset{}} -> true
            {:ok, _} -> false
          end
        else
          true
        end
      end
    end
  end
end
