defmodule PrismaticCore.Schema.Storage.AdapterTest do
  use ExUnit.Case, async: false

  alias PrismaticCore.Schema.Storage.Adapter

  describe "registration and configuration validation" do
    test "validates default configs for all adapters" do
      for type <- [:ets, :ecto, :meilisearch, :kuzudb, :redis, :s3] do
        config = Adapter.default_config(type)
        assert is_map(config)
        assert Adapter.validate_config(type, config) == :ok
      end
    end

    test "invalid config returns error" do
      assert {:error, _} = Adapter.validate_config(:ets, %{invalid: true})
      assert {:error, _} = Adapter.validate_config(:ecto, %{})
    end

    test "changeset validates required fields" do
      changeset = Adapter.changeset(%Adapter{}, %{})
      refute changeset.valid?
      assert %{type: ["can't be blank"]} = errors_on(changeset)
    end

    test "health_changeset sets status and timestamp" do
      now = DateTime.utc_now()
      changeset = Adapter.health_changeset(%Adapter{}, :healthy, now)
      assert changeset.valid?
      assert changeset.changes.status == :healthy
      assert changeset.changes.status_at == now
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
  end
end
