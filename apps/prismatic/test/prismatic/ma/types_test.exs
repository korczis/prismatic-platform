defmodule Prismatic.MA.TypesTest do
  @moduledoc """
  The report contract in `Prismatic.MA.Types`.

  Regression for GitLab #2093: the types had no way to say "this source could
  not be read", so a failed fetch could only be represented as an empty list.
  """
  use ExUnit.Case, async: true

  alias Prismatic.MA.Types

  defp type_source(name) do
    {:ok, types} = Code.Typespec.fetch_types(Types)

    types
    |> Enum.find_value(fn {:type, {type_name, _, _} = type} -> type_name == name && type end)
    |> then(&Code.Typespec.type_to_quoted/1)
    |> Macro.to_string()
  end

  test "the report types are defined" do
    {:ok, types} = Code.Typespec.fetch_types(Types)
    names = for {:type, {name, _definition, _args}} <- types, do: name

    for name <- [:subject_ref, :source_result, :company, :legal, :risk, :report] do
      assert name in names
    end
  end

  test "a source result has an explicit status that can say unavailable" do
    source = type_source(:source_result)

    assert source =~ ":unavailable"
    assert source =~ ":partial"
    assert source =~ "error"
  end

  test "a risk can be incomplete and names the sources that were not read" do
    source = type_source(:risk)

    assert source =~ ":incomplete"
    assert source =~ "unavailable_sources"
  end

  test "a subject reference can carry the register's subjektId and deletion state" do
    source = type_source(:subject_ref)

    assert source =~ "subjekt_id"
    assert source =~ "struck_off"
  end
end
