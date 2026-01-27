defmodule PrismaticMycelialNx.Testing.Macros.CRDTPropertyTest do
  @moduledoc """
  Macro for generating CRDT property tests.

  Automatically verifies that CRDT implementations satisfy the mathematical
  properties required for conflict-free replicated data types:

  - **Commutativity**: merge(a, b) == merge(b, a)
  - **Associativity**: merge(merge(a, b), c) == merge(a, merge(b, c))
  - **Idempotency**: merge(a, a) == a

  ## Usage

      defmodule MyCRDTPropertyTest do
        use PrismaticMycelialNx.Testing.Macros.CRDTPropertyTest,
          module: MyCRDT,
          generator: :my_crdt_gen

        # Define the generator
        defp my_crdt_gen do
          gen all node_id <- string(:alphanumeric),
                  value <- integer() do
            MyCRDT.new(node_id, value)
          end
        end
      end

  ## Generated Properties

  - Commutativity of merge
  - Associativity of merge
  - Idempotency of merge
  - Encode/decode round-trip
  - Monotonicity (if applicable)

  ## Options

  - `:module` - CRDT module under test (required)
  - `:generator` - Atom name of generator function (required)
  - `:value_extractor` - Function to extract comparable value (default: &Module.value/1)
  - `:additional_properties` - Extra properties to verify
  """

  @doc """
  Generates CRDT property tests.
  """
  defmacro __using__(opts) do
    module = Keyword.fetch!(opts, :module)
    generator_name = Keyword.fetch!(opts, :generator)
    _value_extractor = Keyword.get(opts, :value_extractor)

    quote do
      use ExUnit.Case, async: true
      use ExUnitProperties

      @moduletag :property
      @moduletag :crdt

      describe "#{inspect(unquote(module))} CRDT properties" do
        property "merge is commutative" do
          check all(
                  a <- unquote(generator_name)(),
                  b <- unquote(generator_name)()
                ) do
            merged_ab = unquote(module).merge(a, b)
            merged_ba = unquote(module).merge(b, a)

            assert unquote(module).value(merged_ab) == unquote(module).value(merged_ba),
                   "merge(a, b) should equal merge(b, a)"
          end
        end

        property "merge is associative" do
          check all(
                  a <- unquote(generator_name)(),
                  b <- unquote(generator_name)(),
                  c <- unquote(generator_name)()
                ) do
            merged_ab_c = unquote(module).merge(unquote(module).merge(a, b), c)
            merged_a_bc = unquote(module).merge(a, unquote(module).merge(b, c))

            assert unquote(module).value(merged_ab_c) == unquote(module).value(merged_a_bc),
                   "merge(merge(a, b), c) should equal merge(a, merge(b, c))"
          end
        end

        property "merge is idempotent" do
          check all(x <- unquote(generator_name)()) do
            merged = unquote(module).merge(x, x)

            assert unquote(module).value(merged) == unquote(module).value(x),
                   "merge(x, x) should equal x"
          end
        end

        property "encode/decode preserves value" do
          check all(x <- unquote(generator_name)()) do
            encoded = unquote(module).encode(x)
            {:ok, decoded} = unquote(module).decode(encoded, x.node_id)

            assert unquote(module).value(decoded) == unquote(module).value(x),
                   "decode(encode(x)) should preserve value"
          end
        end
      end
    end
  end

  @doc """
  Generates additional monotonicity test for grow-only CRDTs.

  ## Usage

      # Inside test module
      use_monotonicity_test(MyGCounter, :my_generator, :increment)
  """
  defmacro use_monotonicity_test(module, generator_fn, operation) do
    quote do
      property "#{unquote(operation)} maintains monotonicity" do
        check all(
                crdt <- unquote(generator_fn)(),
                amount <- positive_integer()
              ) do
          before_value = unquote(module).value(crdt)
          after_crdt = apply(unquote(module), unquote(operation), [crdt, amount])
          after_value = unquote(module).value(after_crdt)

          assert after_value >= before_value,
                 "#{unquote(operation)} should maintain monotonicity"
        end
      end
    end
  end

  @doc """
  Generates convergence test for distributed CRDT scenario.

  ## Usage

      use_convergence_test(MyCounter, :increment)
  """
  defmacro use_convergence_test(module, operation) do
    quote do
      property "distributed operations converge" do
        check all(
                ops_a <- list_of(positive_integer(), max_length: 10),
                ops_b <- list_of(positive_integer(), max_length: 10)
              ) do
          # Simulate two independent nodes
          crdt_a =
            Enum.reduce(ops_a, unquote(module).new("node-a"), fn val, acc ->
              apply(unquote(module), unquote(operation), [acc, val])
            end)

          crdt_b =
            Enum.reduce(ops_b, unquote(module).new("node-b"), fn val, acc ->
              apply(unquote(module), unquote(operation), [acc, val])
            end)

          # Merge in both directions
          final_a = unquote(module).merge(crdt_a, crdt_b)
          final_b = unquote(module).merge(crdt_b, crdt_a)

          # Both should converge to same value
          assert unquote(module).value(final_a) == unquote(module).value(final_b),
                 "Distributed operations should converge to same value"
        end
      end
    end
  end
end
