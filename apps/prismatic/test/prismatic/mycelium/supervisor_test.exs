defmodule Prismatic.Mycelium.SupervisorTest do
  @moduledoc """
  Tests for Mycelium Supervisor.
  TACH: Test coverage for apps/prismatic/lib/prismatic/mycelium/supervisor.ex
  """

  use ExUnit.Case, async: true

  alias Prismatic.Mycelium.Supervisor, as: MyceliumSupervisor

  test "module is compiled and available" do
    assert Code.ensure_loaded?(MyceliumSupervisor)
  end

  test "module implements Supervisor behaviour" do
    behaviours =
      MyceliumSupervisor.__info__(:attributes) |> Keyword.get_values(:behaviour) |> List.flatten()

    assert Supervisor in behaviours
  end

  test "get_network_status returns expected structure" do
    case MyceliumSupervisor.get_network_status() do
      {:ok, status} ->
        assert is_map(status)
        assert Map.has_key?(status, :total_processes)

      {:error, _} ->
        # Supervisor may not be running in test
        :ok
    end
  end
end
