defmodule Prismatic.Registries.JsonSafeTest do
  @moduledoc """
  Regression: registry results holding a `Decimal` or a tuple raised
  `Protocol.UndefinedError` in `Jason.encode!/2` (GitLab #2093).
  """
  use ExUnit.Case, async: true

  alias Prismatic.Registries.JsonSafe

  doctest JsonSafe

  test "the raw term cannot be encoded, the converted one can" do
    term = %{
      amount: Decimal.new("3332977562.28"),
      registry: %{status: :error, reason: {:api_error, 500, %{"kod" => "CHYBA"}}},
      since: ~D[2007-07-16],
      fetched_at: ~U[2026-10-08 08:00:00Z],
      crash: %ArgumentError{message: "boom"},
      nested: [%{share: Decimal.new("50")}, {:ok, nil}]
    }

    assert_raise Protocol.UndefinedError, fn -> Jason.encode!(term) end

    assert term |> JsonSafe.convert() |> Jason.encode!() |> Jason.decode!() == %{
             "amount" => "3332977562.28",
             "registry" => %{
               "status" => "error",
               "reason" => ["api_error", 500, %{"kod" => "CHYBA"}]
             },
             "since" => "2007-07-16",
             "fetched_at" => "2026-10-08T08:00:00Z",
             "crash" => ~s(%ArgumentError{message: "boom"}),
             "nested" => [%{"share" => "50"}, ["ok", nil]]
           }
  end

  test "non-string map keys and process terms become text" do
    converted = JsonSafe.convert(%{{:a, 1} => self(), 2 => make_ref()})

    assert Map.keys(converted) |> Enum.sort() == ["2", "{:a, 1}"]
    assert Enum.all?(Map.values(converted), &is_binary/1)
    assert Jason.encode!(converted)
  end
end
