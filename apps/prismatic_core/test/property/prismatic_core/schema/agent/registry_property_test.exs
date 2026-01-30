defmodule PrismaticCore.Schema.Agent.RegistryPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.Schema.Agent.Registry.

  Tests use correctly-typed generators matching each function's guard clauses
  and type expectations.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Schema.Agent.Registry

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  defp registry_struct_gen do
    StreamData.fixed_map(%{
      id: StreamData.map(StreamData.constant(nil), fn _ -> Ecto.UUID.generate() end),
      name: non_empty_string(),
      type: StreamData.member_of(["worker", "coordinator", "specialist"]),
      status: StreamData.member_of([:active, :inactive, :starting, :stopping]),
      capabilities: StreamData.list_of(non_empty_string(), max_length: 5),
      last_heartbeat:
        StreamData.member_of([
          nil,
          DateTime.utc_now() |> DateTime.truncate(:second),
          DateTime.utc_now() |> DateTime.add(-120, :second) |> DateTime.truncate(:second)
        ])
    })
    |> StreamData.map(fn attrs ->
      struct(Registry, attrs)
    end)
  end

  @tag :property
  property "changeset/2 returns Ecto.Changeset for struct input" do
    check all attrs <- StreamData.fixed_map(%{
                name: non_empty_string(),
                type: non_empty_string()
              }) do
      agent = %Registry{}
      result = Registry.changeset(agent, attrs)
      assert %Ecto.Changeset{} = result
    end
  end

  @tag :property
  property "status_changeset/3 returns Ecto.Changeset" do
    check all status <- StreamData.member_of([:active, :inactive, :starting, :stopping]) do
      agent = %Registry{}
      result = Registry.status_changeset(agent, status)
      assert %Ecto.Changeset{} = result
    end
  end

  @tag :property
  property "heartbeat_changeset/2 returns Ecto.Changeset" do
    check all _ <- StreamData.constant(nil) do
      agent = %Registry{}
      result = Registry.heartbeat_changeset(agent)
      assert %Ecto.Changeset{} = result
    end
  end

  @tag :property
  property "register/4 returns changeset for valid pid" do
    check all name <- non_empty_string(),
              type <- non_empty_string() do
      result = Registry.register(name, type, self())
      assert %Ecto.Changeset{} = result
    end
  end

  @tag :property
  property "deterministic_id/2 produces consistent UUIDs" do
    check all name <- non_empty_string(),
              node <- non_empty_string() do
      id1 = Registry.deterministic_id(name, node)
      id2 = Registry.deterministic_id(name, node)
      assert id1 == id2
      assert is_binary(id1)
    end
  end

  @tag :property
  property "alive?/2 returns boolean for valid Registry structs" do
    check all timeout <- StreamData.positive_integer() do
      agent_nil = %Registry{
        id: Ecto.UUID.generate(),
        name: "test-agent",
        type: :worker,
        status: :active,
        last_heartbeat: nil
      }

      assert Registry.alive?(agent_nil, timeout) == false

      agent_recent = %Registry{
        id: Ecto.UUID.generate(),
        name: "test-agent",
        type: :worker,
        status: :active,
        last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      result = Registry.alive?(agent_recent, timeout)
      assert is_boolean(result)
    end
  end

  @tag :property
  property "with_capability/2 filters agents by capability" do
    check all capability <- non_empty_string() do
      matching = %Registry{
        id: Ecto.UUID.generate(),
        name: "agent-1",
        type: "worker",
        status: :active,
        capabilities: [capability, "other"]
      }

      non_matching = %Registry{
        id: Ecto.UUID.generate(),
        name: "agent-2",
        type: "worker",
        status: :active,
        capabilities: ["unrelated"]
      }

      result = Registry.with_capability([matching, non_matching], capability)
      assert length(result) == 1
      assert hd(result).name == "agent-1"
    end
  end

  @tag :property
  property "with_status/2 filters agents by status" do
    check all status <- StreamData.member_of([:active, :inactive]) do
      agents = [
        %Registry{
          id: Ecto.UUID.generate(),
          name: "active-agent",
          type: "worker",
          status: :active,
          capabilities: []
        },
        %Registry{
          id: Ecto.UUID.generate(),
          name: "inactive-agent",
          type: "worker",
          status: :inactive,
          capabilities: []
        }
      ]

      result = Registry.with_status(agents, status)
      assert Enum.all?(result, fn a -> a.status == status end)
    end
  end

  @tag :property
  property "with_type/2 filters agents by type" do
    check all type <- non_empty_string() do
      matching = %Registry{
        id: Ecto.UUID.generate(),
        name: "agent-1",
        type: type,
        status: :active,
        capabilities: []
      }

      non_matching = %Registry{
        id: Ecto.UUID.generate(),
        name: "agent-2",
        type: "different-type",
        status: :active,
        capabilities: []
      }

      result = Registry.with_type([matching, non_matching], type)

      if type == "different-type" do
        assert length(result) == 2
      else
        assert length(result) == 1
        assert hd(result).name == "agent-1"
      end
    end
  end

  @tag :property
  property "count_by_status/1 returns status counts" do
    check all statuses <- StreamData.list_of(
                StreamData.member_of([:active, :inactive, :starting]),
                min_length: 1,
                max_length: 10
              ) do
      agents =
        Enum.map(statuses, fn status ->
          %Registry{
            id: Ecto.UUID.generate(),
            name: "agent-#{:erlang.unique_integer([:positive])}",
            type: "worker",
            status: status,
            capabilities: []
          }
        end)

      result = Registry.count_by_status(agents)
      assert is_map(result)

      total = result |> Map.values() |> Enum.sum()
      assert total == length(agents)
    end
  end
end
