defmodule Prismatic.PromptLibrary.ContentHashTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.PromptLibrary.ContentHash

  doctest ContentHash

  describe "compute/1 (unit)" do
    test "returns a lowercase 64-char sha256 hex string" do
      hash = ContentHash.compute(%{user_template: "Hello"})

      assert String.length(hash) == 64
      assert hash =~ ~r/^[0-9a-f]{64}$/
    end

    test "is deterministic for identical input" do
      map = %{
        user_template: "Hi {{name}}",
        variable_schema: %{"name" => %{"type" => "string"}},
        defaults: %{"name" => "world"}
      }

      assert ContentHash.compute(map) == ContentHash.compute(map)
    end

    test "different user_template produces a different hash" do
      base = %{user_template: "Hello"}
      changed = %{user_template: "Goodbye"}

      refute ContentHash.compute(base) == ContentHash.compute(changed)
    end

    test "map key insertion order does not affect the hash" do
      a = %{}
      a = Map.put(a, :user_template, "T")
      a = Map.put(a, :defaults, %{"a" => 1, "b" => 2, "c" => 3})
      a = Map.put(a, :variable_schema, %{"x" => %{"type" => "string"}})

      b = %{}
      b = Map.put(b, :variable_schema, %{"x" => %{"type" => "string"}})
      b = Map.put(b, :defaults, %{"c" => 3, "b" => 2, "a" => 1})
      b = Map.put(b, :user_template, "T")

      assert ContentHash.compute(a) == ContentHash.compute(b)
    end

    test "nested map key order (inside variable_schema) does not affect the hash" do
      a = %{
        user_template: "T",
        variable_schema: %{
          "topic" => %{"type" => "string", "required" => true, "description" => "d"}
        }
      }

      b = %{
        user_template: "T",
        variable_schema: %{
          "topic" => %{"description" => "d", "required" => true, "type" => "string"}
        }
      }

      assert ContentHash.compute(a) == ContentHash.compute(b)
    end

    test "atom-keyed and string-keyed executable fields are read equivalently" do
      atoms = %{user_template: "T", defaults: %{"a" => 1}}
      strings = %{"user_template" => "T", "defaults" => %{"a" => 1}}

      assert ContentHash.compute(atoms) == ContentHash.compute(strings)
    end
  end

  describe "compute/1 metadata exclusion" do
    @executable %{
      system_template: "sys",
      developer_template: "dev",
      user_template: "Hello {{name}}",
      assistant_prefill_template: "pre",
      variable_schema: %{"name" => %{"type" => "string"}},
      defaults: %{"name" => "x"},
      execution_defaults: %{"temperature" => 0},
      output_contract: %{"type" => "json"}
    }

    test "changing changelog alone does not change the hash" do
      base = ContentHash.compute(@executable)
      with_changelog = ContentHash.compute(Map.put(@executable, :changelog, "v2 notes"))
      other_changelog = ContentHash.compute(Map.put(@executable, :changelog, "totally different"))

      assert base == with_changelog
      assert base == other_changelog
    end

    test "changing examples alone does not change the hash" do
      base = ContentHash.compute(@executable)
      with_examples = ContentHash.compute(Map.put(@executable, :examples, [%{"in" => "a"}]))

      assert base == with_examples
    end

    test "changing an executable field DOES change the hash" do
      base = ContentHash.compute(@executable)
      changed = ContentHash.compute(Map.put(@executable, :user_template, "Bye {{name}}"))

      refute base == changed
    end
  end

  # --- property tests ---

  # A JSON-safe leaf value.
  defp leaf_value do
    one_of([
      string(:printable, max_length: 12),
      integer(),
      boolean(),
      constant(nil)
    ])
  end

  # A (possibly nested) JSON-safe map with string keys.
  defp json_map(depth) when depth <= 0 do
    map_of(string(:alphanumeric, min_length: 1, max_length: 6), leaf_value(), max_length: 4)
  end

  defp json_map(depth) do
    map_of(
      string(:alphanumeric, min_length: 1, max_length: 6),
      one_of([leaf_value(), json_map(depth - 1)]),
      max_length: 4
    )
  end

  # Generator for a map of executable fields.
  defp executable_map do
    gen all(
          templates <-
            fixed_map(%{
              system_template: one_of([string(:printable, max_length: 20), constant(nil)]),
              developer_template: one_of([string(:printable, max_length: 20), constant(nil)]),
              user_template: string(:printable, min_length: 1, max_length: 20),
              assistant_prefill_template:
                one_of([string(:printable, max_length: 20), constant(nil)])
            }),
          variable_schema <- json_map(2),
          defaults <- json_map(2),
          execution_defaults <- json_map(1),
          output_contract <- one_of([json_map(1), constant(nil)])
        ) do
      Map.merge(templates, %{
        variable_schema: variable_schema,
        defaults: defaults,
        execution_defaults: execution_defaults,
        output_contract: output_contract
      })
    end
  end

  # Rebuild a map by re-inserting its pairs in a shuffled order (recursively),
  # yielding a logically-identical map with different insertion order.
  defp reshuffle(map) when is_map(map) do
    map
    |> Enum.map(fn {k, v} -> {k, reshuffle(v)} end)
    |> Enum.shuffle()
    |> Map.new()
  end

  defp reshuffle(other), do: other

  property "hash is deterministic (same input hashes to same value twice)" do
    check all(m <- executable_map()) do
      assert ContentHash.compute(m) == ContentHash.compute(m)
    end
  end

  property "hash is order-independent (shuffled insertion order hashes identically)" do
    check all(m <- executable_map()) do
      shuffled = m |> Enum.into(%{}) |> reshuffle()
      assert ContentHash.compute(m) == ContentHash.compute(shuffled)
    end
  end

  property "hash only depends on the executable fields" do
    check all(
            m <- executable_map(),
            changelog <- string(:printable, max_length: 30),
            examples <- list_of(json_map(1), max_length: 3)
          ) do
      decorated = Map.merge(m, %{changelog: changelog, examples: examples})
      assert ContentHash.compute(m) == ContentHash.compute(decorated)
    end
  end
end
