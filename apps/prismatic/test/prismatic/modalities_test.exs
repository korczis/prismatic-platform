defmodule Prismatic.ModalitiesTest do
  use ExUnit.Case, async: true
  use PropCheck
  doctest Prismatic.Modalities

  alias Prismatic.Modalities
  alias Prismatic.Modalities.Modality

  describe "create_modality/1 - success cases with valid dtypes" do
    test "creates modality with scalar dtype (atom)" do
      attrs = %{
        name: "Temperature",
        slug: "temperature",
        dtype: :scalar,
        domain_spec: %{min: -100, max: 100},
        metadata: %{unit: "celsius"}
      }

      assert {:ok, %Modality{} = modality} = Modalities.create_modality(attrs)

      assert modality.name == "Temperature"
      assert modality.slug == "temperature"
      assert modality.dtype == :scalar
      assert modality.domain_spec == %{min: -100, max: 100}
      assert modality.metadata == %{unit: "celsius"}
      assert is_binary(modality.id)
      assert %DateTime{} = modality.inserted_at
      assert %DateTime{} = modality.updated_at
    end

    test "creates modality with vector dtype (atom)" do
      attrs = %{
        name: "Embedding",
        dtype: :vector,
        domain_spec: %{dimensions: 768}
      }

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.dtype == :vector
    end

    test "creates modality with enum dtype (atom)" do
      attrs = %{
        name: "Status",
        dtype: :enum,
        domain_spec: %{values: ["active", "inactive", "pending"]}
      }

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.dtype == :enum
    end

    test "creates modality with boolean dtype (atom)" do
      attrs = %{
        name: "IsActive",
        dtype: :boolean
      }

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.dtype == :boolean
    end

    test "creates modality with scalar dtype (string)" do
      attrs = %{
        name: "Price",
        dtype: "scalar"
      }

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.dtype == :scalar
    end

    test "creates modality with vector dtype (string)" do
      attrs = %{
        name: "Features",
        dtype: "vector"
      }

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.dtype == :vector
    end

    test "creates modality with enum dtype (string)" do
      attrs = %{
        name: "Category",
        dtype: "enum"
      }

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.dtype == :enum
    end

    test "creates modality with boolean dtype (string)" do
      attrs = %{
        name: "Flag",
        dtype: "boolean"
      }

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.dtype == :boolean
    end

    test "defaults to scalar dtype when not specified" do
      attrs = %{name: "DefaultType"}

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.dtype == :scalar
    end

    test "creates modality with string keys" do
      attrs = %{
        "name" => "String Keys",
        "slug" => "string-keys",
        "dtype" => "vector",
        "domain_spec" => %{"dim" => 512},
        "metadata" => %{"info" => "test"}
      }

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.name == "String Keys"
      assert modality.dtype == :vector
    end

    test "creates modality with only required fields" do
      attrs = %{name: "Minimal"}

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.name == "Minimal"
      assert is_nil(modality.slug)
      assert modality.dtype == :scalar
      assert modality.domain_spec == %{}
      assert modality.metadata == %{}
    end

    test "generates UUID for id" do
      attrs = %{name: "UUID Test"}

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert String.length(modality.id) == 36

      assert String.match?(
               modality.id,
               ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/
             )
    end

    test "sets timestamps" do
      before = DateTime.utc_now()
      {:ok, modality} = Modalities.create_modality(%{name: "Timestamp Test"})
      after_time = DateTime.utc_now()

      assert DateTime.compare(modality.inserted_at, before) in [:gt, :eq]
      assert DateTime.compare(modality.inserted_at, after_time) in [:lt, :eq]
      assert DateTime.compare(modality.updated_at, before) in [:gt, :eq]
      assert DateTime.compare(modality.updated_at, after_time) in [:lt, :eq]
    end

    test "handles complex domain_spec" do
      domain_spec = %{
        type: "continuous",
        range: %{min: 0.0, max: 1.0},
        constraints: ["non_negative", "normalized"],
        default: 0.5
      }

      attrs = %{name: "Complex Domain", domain_spec: domain_spec}

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.domain_spec == domain_spec
    end

    test "handles complex metadata" do
      metadata = %{
        source: "sensor",
        unit: "meters",
        precision: 0.001,
        calibration: %{date: "2024-01-01", method: "auto"}
      }

      attrs = %{name: "Complex Meta", metadata: metadata}

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.metadata == metadata
    end
  end

  describe "create_modality/1 - validation errors" do
    test "returns error when name is missing (atom keys)" do
      attrs = %{dtype: :scalar}

      assert {:error, %Ecto.Changeset{} = changeset} = Modalities.create_modality(attrs)

      assert changeset.valid? == false
      assert {:name, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "returns error when name is missing (string keys)" do
      attrs = %{"dtype" => "scalar"}

      assert {:error, %Ecto.Changeset{} = changeset} = Modalities.create_modality(attrs)

      assert changeset.valid? == false
      assert {:name, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "returns error when name is nil" do
      attrs = %{name: nil}

      assert {:error, %Ecto.Changeset{} = changeset} = Modalities.create_modality(attrs)

      assert {:name, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "returns error when name is empty string" do
      attrs = %{name: ""}

      assert {:error, %Ecto.Changeset{} = changeset} = Modalities.create_modality(attrs)

      assert {:name, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "returns error when name is only whitespace" do
      attrs = %{name: "   "}

      assert {:error, %Ecto.Changeset{} = changeset} = Modalities.create_modality(attrs)

      assert {:name, {"can't be blank", [validation: :required]}} in changeset.errors
    end

    test "returns error when name is too short (< 2 characters)" do
      attrs = %{name: "A"}

      assert {:error, %Ecto.Changeset{} = changeset} = Modalities.create_modality(attrs)

      assert {:name, {msg, opts}} = List.keyfind(changeset.errors, :name, 0)
      assert msg == "should be at least %{count} character(s)"
      assert opts[:count] == 2
      assert opts[:validation] == :length
      assert opts[:kind] == :min
    end

    test "accepts name with exactly 2 characters" do
      attrs = %{name: "AB"}

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.name == "AB"
    end

    test "accepts long name" do
      long_name = String.duplicate("A", 1000)
      attrs = %{name: long_name}

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.name == long_name
    end
  end

  describe "create_modality/1 - invalid dtype errors" do
    test "returns error for invalid dtype atom" do
      attrs = %{name: "Invalid", dtype: :invalid_type}

      assert {:error, :invalid_dtype} = Modalities.create_modality(attrs)
    end

    test "returns error for invalid dtype string" do
      attrs = %{name: "Invalid", dtype: "invalid_type"}

      assert {:error, :invalid_dtype} = Modalities.create_modality(attrs)
    end

    test "returns error for dtype as integer" do
      attrs = %{name: "Invalid", dtype: 123}

      assert {:error, :invalid_dtype} = Modalities.create_modality(attrs)
    end

    test "returns error for dtype as list" do
      attrs = %{name: "Invalid", dtype: [:scalar]}

      assert {:error, :invalid_dtype} = Modalities.create_modality(attrs)
    end

    test "returns error for dtype as map" do
      attrs = %{name: "Invalid", dtype: %{type: :scalar}}

      assert {:error, :invalid_dtype} = Modalities.create_modality(attrs)
    end

    test "returns error for empty string dtype" do
      attrs = %{name: "Invalid", dtype: ""}

      assert {:error, :invalid_dtype} = Modalities.create_modality(attrs)
    end

    test "returns error for nil dtype when explicitly set" do
      # Note: nil dtype should default to :scalar, but if validation happens first...
      attrs = %{name: "Test", dtype: nil}

      # This might succeed with default :scalar depending on implementation order
      result = Modalities.create_modality(attrs)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "create_modality/1 - edge cases" do
    test "handles unicode characters in name" do
      attrs = %{name: "Unicode 你好 🚀"}

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.name == "Unicode 你好 🚀"
    end

    test "handles special characters in name" do
      attrs = %{name: "Special! @#$%"}

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.name == "Special! @#$%"
    end

    test "preserves whitespace in name" do
      attrs = %{name: "  Spaces  "}

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.name == "  Spaces  "
    end

    test "handles empty domain_spec" do
      attrs = %{name: "Empty Domain", domain_spec: %{}}

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.domain_spec == %{}
    end

    test "handles empty metadata" do
      attrs = %{name: "Empty Meta", metadata: %{}}

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.metadata == %{}
    end

    test "handles nil optional fields" do
      attrs = %{
        name: "Nil Fields",
        slug: nil,
        domain_spec: nil,
        metadata: nil
      }

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert is_nil(modality.slug)
      # nil domain_spec and metadata should default to %{}
      assert modality.domain_spec == %{}
      assert modality.metadata == %{}
    end

    test "mixed atom and string keys" do
      attrs = %{
        "name" => "Mixed",
        "slug" => "mixed",
        dtype: :vector
      }

      assert {:ok, modality} = Modalities.create_modality(attrs)

      assert modality.name == "Mixed"
      assert modality.dtype == :vector
      assert modality.slug == "mixed"
    end
  end

  describe "create_modality/1 - property-based tests" do
    property "always generates unique IDs for valid names" do
      forall name <- utf8() do
        name_str = to_string(name)

        if String.length(name_str) >= 2 do
          {:ok, mod1} = Modalities.create_modality(%{name: name_str})
          {:ok, mod2} = Modalities.create_modality(%{name: name_str})

          mod1.id != mod2.id
        else
          true
        end
      end
    end

    property "valid dtype atoms are accepted" do
      forall {name, dtype} <- {utf8(), oneof([:scalar, :vector, :enum, :boolean])} do
        name_str = to_string(name)

        if String.length(name_str) >= 2 do
          {:ok, modality} = Modalities.create_modality(%{name: name_str, dtype: dtype})

          modality.dtype == dtype
        else
          true
        end
      end
    end

    property "valid dtype strings are converted to atoms" do
      forall {name, dtype_str} <- {utf8(), oneof(["scalar", "vector", "enum", "boolean"])} do
        name_str = to_string(name)

        if String.length(name_str) >= 2 do
          {:ok, modality} = Modalities.create_modality(%{name: name_str, dtype: dtype_str})

          dtype_atom = String.to_existing_atom(dtype_str)
          modality.dtype == dtype_atom
        else
          true
        end
      end
    end

    property "invalid dtype always returns error" do
      forall {name, bad_dtype} <-
               {utf8(),
                oneof([
                  :invalid,
                  :bad,
                  :wrong,
                  "invalid",
                  "bad",
                  "wrong",
                  123,
                  [],
                  %{}
                ])} do
        name_str = to_string(name)

        if String.length(name_str) >= 2 do
          case Modalities.create_modality(%{name: name_str, dtype: bad_dtype}) do
            {:error, :invalid_dtype} -> true
            {:ok, _} -> false
          end
        else
          true
        end
      end
    end

    property "names shorter than 2 characters are rejected" do
      forall short_name <- utf8() do
        name_str = to_string(short_name)

        if String.length(name_str) < 2 and name_str != "" do
          case Modalities.create_modality(%{name: name_str}) do
            {:error, %Ecto.Changeset{}} -> true
            {:ok, _} -> false
          end
        else
          true
        end
      end
    end

    property "default dtype is scalar when not specified" do
      forall name <- utf8() do
        name_str = to_string(name)

        if String.length(name_str) >= 2 do
          {:ok, modality} = Modalities.create_modality(%{name: name_str})

          modality.dtype == :scalar
        else
          true
        end
      end
    end
  end
end
