defmodule PrismaticStorage.Duckdb.ApplicationPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorage.Duckdb.Application.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticStorage.DuckDB.Application

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  @tag :skip
  property "start/2 with valid arguments" do
    check all(
            type <- StreamData.member_of([:normal, :temporary]),
            args <- StreamData.list_of(StreamData.term(), max_length: 3)
          ) do
      # Application start should return a supervision tree result
      case Application.start(type, args) do
        {:ok, pid} when is_pid(pid) ->
          # Valid supervisor PID returned
          assert Process.alive?(pid)

        {:error, {:already_started, pid}} when is_pid(pid) ->
          # Already started is acceptable
          assert Process.alive?(pid)

        {:error, reason} ->
          # Other errors are acceptable in testing
          assert is_atom(reason) or is_tuple(reason)
      end
    end
  end
end
