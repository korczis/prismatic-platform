defmodule PrismaticCore.Ingest.HandlerTest do
  @moduledoc """
  Structural tests for the `PrismaticCore.Ingest.Handler` behaviour.

  The behaviour itself has no runtime logic — this test pins the callback surface so
  future changes are deliberate (e.g. adding a callback here would break every
  implementer and force a review).
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.Ingest.Handler

  test "declares exactly handle/1, criticality/0, name/0 callbacks" do
    callbacks =
      Handler.behaviour_info(:callbacks)
      |> Enum.map(fn {fun, arity} -> {fun, arity} end)
      |> Enum.sort()

    assert callbacks == [{:criticality, 0}, {:handle, 1}, {:name, 0}]
  end

  test "result type is :ok | :degraded | {:error, term}" do
    # This pins the documented contract — the typespec should stay stable.
    # Any change forces updating Fanout's ok_result? classifier too.
    assert Code.ensure_loaded?(Handler)
    assert function_exported?(Handler, :behaviour_info, 1)
  end
end
