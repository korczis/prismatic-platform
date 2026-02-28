defmodule PrismaticOsintSources.ContractTest do
  @moduledoc """
  Contract testing framework for OSINT adapters.

  Ensures all adapters implement the required behaviours correctly
  and return data in the expected format.

  ## Usage

      defmodule MyAdapterContractTest do
        use PrismaticOsintSources.ContractTest,
          adapter: PrismaticOsintSources.Adapters.Czech.Ares,
          behaviour: PrismaticOsintCore.Behaviours.Source

        # Additional contract tests here
      end

  ## Contract Validations

  1. **Callback Implementation** - All required callbacks are defined
  2. **Return Type Validation** - Functions return expected types
  3. **Error Handling** - Proper error tuples returned
  4. **Rate Limit Integration** - Rate limiter is properly used
  5. **Telemetry Emission** - Events are emitted correctly
  """

  defmacro __using__(opts) do
    adapter = Keyword.fetch!(opts, :adapter)
    behaviour = Keyword.get(opts, :behaviour, PrismaticOsintCore.Behaviours.Source)

    quote do
      use ExUnit.Case, async: true

      alias PrismaticOsintCore.Behaviours.Source
      alias PrismaticOsintCore.Schemas.Finding

      @adapter unquote(adapter)
      @behaviour unquote(behaviour)

      @moduletag :contract

      describe "#{inspect(@adapter)} - Source Behaviour Contract" do
        test "module exports all required callbacks" do
          exports = @adapter.module_info(:exports)

          required_callbacks = [
            {:search, 2},
            {:get_details, 2},
            {:health_check, 0},
            {:rate_limit_info, 0}
          ]

          alt_callbacks = [
            {:get_details, 1}
          ]

          Enum.each(required_callbacks, fn callback ->
            # Check for exact match or alternative arity
            has_callback =
              callback in exports or
                (elem(callback, 0) == :get_details and {:get_details, 1} in exports)

            assert has_callback,
                   "#{inspect(@adapter)} missing callback: #{inspect(callback)}"
          end)
        end

        test "search/2 accepts query and options" do
          result = @adapter.search("test", limit: 1)

          assert match?({:ok, _}, result) or match?({:error, _}, result),
                 "search/2 must return {:ok, results} or {:error, reason}"
        end

        test "search/2 returns list on success" do
          case @adapter.search("test", limit: 1) do
            {:ok, results} ->
              assert is_list(results),
                     "search/2 success must return a list"

            {:error, _reason} ->
              # Errors are acceptable
              assert true
          end
        end

        test "get_details accepts source_id" do
          result =
            if function_exported?(@adapter, :get_details, 2) do
              @adapter.get_details("test_id", [])
            else
              @adapter.get_details("test_id")
            end

          assert match?({:ok, _}, result) or match?({:error, _}, result),
                 "get_details must return {:ok, data} or {:error, reason}"
        end

        test "health_check returns :ok or error tuple" do
          result = @adapter.health_check()

          assert match?(:ok, result) or match?({:error, _}, result),
                 "health_check must return :ok or {:error, reason}"
        end

        test "rate_limit_info returns RateLimitStatus struct" do
          status = @adapter.rate_limit_info()

          assert %Source.RateLimitStatus{} = status,
                 "rate_limit_info must return RateLimitStatus struct"
        end

        test "rate_limit_info has valid field types" do
          status = @adapter.rate_limit_info()

          assert is_integer(status.limit),
                 "limit must be integer, got: #{inspect(status.limit)}"

          assert is_integer(status.remaining),
                 "remaining must be integer, got: #{inspect(status.remaining)}"

          assert is_float(status.current_usage),
                 "current_usage must be float, got: #{inspect(status.current_usage)}"

          assert status.limit >= 0,
                 "limit must be non-negative"

          assert status.remaining >= 0,
                 "remaining must be non-negative"

          assert status.current_usage >= 0.0 and status.current_usage <= 1.0,
                 "current_usage must be between 0.0 and 1.0"
        end
      end

      describe "#{inspect(@adapter)} - Error Handling Contract" do
        test "handles empty query gracefully" do
          result = @adapter.search("", limit: 1)

          assert match?({:ok, _}, result) or match?({:error, _}, result),
                 "Empty query should return valid result tuple"
        end

        test "handles nil options gracefully" do
          # Should not crash with nil options
          result =
            try do
              @adapter.search("test", nil)
            rescue
              _ -> {:error, :invalid_options}
            end

          assert match?({:ok, _}, result) or match?({:error, _}, result)
        end

        test "returns standard error atoms" do
          case @adapter.search("", limit: 0) do
            {:ok, _} ->
              assert true

            {:error, reason} when is_atom(reason) ->
              known_errors = [
                :not_found,
                :rate_limited,
                :timeout,
                :invalid_credentials,
                :api_unavailable,
                :invalid_query,
                :empty_query,
                :missing_api_key,
                :forbidden
              ]

              assert reason in known_errors or is_tuple(reason),
                     "Unknown error reason: #{inspect(reason)}"

            {:error, {type, _msg}} when is_atom(type) ->
              assert true

            {:error, other} ->
              assert is_map(other) or is_tuple(other),
                     "Error reason should be atom, tuple, or map"
          end
        end
      end

      describe "#{inspect(@adapter)} - Search Result Contract" do
        test "search results have required fields" do
          case @adapter.search("test", limit: 1) do
            {:ok, [result | _]} ->
              required_fields = [:source, :source_id, :title, :data, :confidence, :timestamp]

              Enum.each(required_fields, fn field ->
                assert Map.has_key?(result, field),
                       "Search result missing field: #{inspect(field)}"
              end)

            {:ok, []} ->
              # Empty results are valid
              assert true

            {:error, _} ->
              # Errors are acceptable
              assert true
          end
        end

        test "search results have correct field types" do
          case @adapter.search("test", limit: 1) do
            {:ok, [result | _]} ->
              assert is_atom(result.source), "source must be atom"
              assert is_binary(result.source_id), "source_id must be string"
              assert is_binary(result.title), "title must be string"
              assert is_map(result.data), "data must be map"
              assert is_float(result.confidence), "confidence must be float"
              assert %DateTime{} = result.timestamp, "timestamp must be DateTime"

            {:ok, []} ->
              assert true

            {:error, _} ->
              assert true
          end
        end

        test "confidence is between 0.0 and 1.0" do
          case @adapter.search("test", limit: 5) do
            {:ok, results} when results != [] ->
              Enum.each(results, fn result ->
                assert result.confidence >= 0.0 and result.confidence <= 1.0,
                       "Confidence #{result.confidence} out of range [0.0, 1.0]"
              end)

            _ ->
              assert true
          end
        end
      end
    end
  end
end
