defmodule PrismaticCore.Schema.Storage.AdapterTest do
  use ExUnit.Case, async: false

  alias PrismaticCore.Schema.Storage.Adapter

  describe "registration and configuration validation" do
    test "validates default configs for all adapters" do
      for type <- [:ets, :ecto, :meilisearch, :kuzudb, :redis, :s3] do
        config = Adapter.default_config(type)
        assert is_map(config)
        # validate_config returns {:ok, config} on success
        assert {:ok, _validated_config} = Adapter.validate_config(type, config)
      end
    end

    test "invalid config returns error" do
      # ETS requires table_name which is missing
      assert {:error, errors} = Adapter.validate_config(:ets, %{invalid: true})
      assert is_list(errors)
      # Ecto accepts empty config (all fields optional)
      assert {:ok, _} = Adapter.validate_config(:ecto, %{})
    end

    test "changeset validates required fields" do
      changeset = Adapter.changeset(%Adapter{}, %{})
      refute changeset.valid?
      # The actual fields are :name and :adapter_type
      assert %{name: ["can't be blank"], adapter_type: ["can't be blank"]} = errors_on(changeset)
    end

    test "health_changeset sets status and timestamp" do
      now = DateTime.utc_now()
      changeset = Adapter.health_changeset(%Adapter{}, :healthy, now)
      assert changeset.valid?
      # The actual field names are :health_status and :last_health_check
      assert changeset.changes.health_status == :healthy
      assert changeset.changes.last_health_check == now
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
