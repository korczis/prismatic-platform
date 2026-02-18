defmodule PrismaticDd.ApplicationTest do
  use ExUnit.Case

  alias PrismaticDd.Application

  describe "module definition" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticDd.Application)
    end

    test "module uses Application behaviour" do
      behaviours =
        PrismaticDd.Application.__info__(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      # The behaviour module is Elixir's Application (not our alias)
      assert Enum.member?(behaviours, Elixir.Application)
    end

    test "exports start/2" do
      assert function_exported?(PrismaticDd.Application, :start, 2)
    end

    test "exports data_dir/0" do
      assert function_exported?(PrismaticDd.Application, :data_dir, 0)
    end
  end

  describe "data_dir/0" do
    test "returns a string" do
      result = Application.data_dir()

      assert is_binary(result)
    end

    test "returns a non-empty string" do
      result = Application.data_dir()

      assert String.length(result) > 0
    end

    test "returned path contains 'priv/data' when no config is set" do
      # When :data_dir is not configured, the fallback uses app_dir + "priv/data"
      original = Elixir.Application.get_env(:prismatic_dd, :data_dir)

      try do
        Elixir.Application.delete_env(:prismatic_dd, :data_dir)

        result = Application.data_dir()

        assert String.contains?(result, "priv/data")
      after
        if original do
          Elixir.Application.put_env(:prismatic_dd, :data_dir, original)
        end
      end
    end

    test "returns configured data_dir when set in application env" do
      original = Elixir.Application.get_env(:prismatic_dd, :data_dir)
      custom_dir = "/tmp/prismatic_dd_test_data_#{System.unique_integer([:positive])}"

      try do
        Elixir.Application.put_env(:prismatic_dd, :data_dir, custom_dir)

        result = Application.data_dir()

        assert result == custom_dir
      after
        case original do
          nil -> Elixir.Application.delete_env(:prismatic_dd, :data_dir)
          value -> Elixir.Application.put_env(:prismatic_dd, :data_dir, value)
        end
      end
    end

    test "fallback uses Application.app_dir/1 base path" do
      original = Elixir.Application.get_env(:prismatic_dd, :data_dir)

      try do
        Elixir.Application.delete_env(:prismatic_dd, :data_dir)

        result = Application.data_dir()
        expected_suffix = Path.join("priv", "data")

        assert String.ends_with?(result, expected_suffix)
      after
        if original do
          Elixir.Application.put_env(:prismatic_dd, :data_dir, original)
        end
      end
    end

    test "returns absolute path when using fallback" do
      original = Elixir.Application.get_env(:prismatic_dd, :data_dir)

      try do
        Elixir.Application.delete_env(:prismatic_dd, :data_dir)

        result = Application.data_dir()

        assert String.starts_with?(result, "/")
      after
        if original do
          Elixir.Application.put_env(:prismatic_dd, :data_dir, original)
        end
      end
    end

    test "config override takes precedence over fallback" do
      original = Elixir.Application.get_env(:prismatic_dd, :data_dir)
      custom_dir = "/custom/dd/data"

      try do
        Elixir.Application.put_env(:prismatic_dd, :data_dir, custom_dir)
        configured_result = Application.data_dir()

        Elixir.Application.delete_env(:prismatic_dd, :data_dir)
        fallback_result = Application.data_dir()

        assert configured_result == custom_dir
        assert configured_result != fallback_result
      after
        case original do
          nil -> Elixir.Application.delete_env(:prismatic_dd, :data_dir)
          value -> Elixir.Application.put_env(:prismatic_dd, :data_dir, value)
        end
      end
    end
  end

  describe "application supervision tree" do
    test "application is started" do
      started_apps =
        Elixir.Application.started_applications()
        |> Enum.map(fn {app, _desc, _vsn} -> app end)

      assert :prismatic_dd in started_apps
    end

    test "supervisor process is alive" do
      assert pid = Process.whereis(PrismaticDd.Supervisor)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "supervisor uses one_for_one strategy" do
      pid = Process.whereis(PrismaticDd.Supervisor)
      {:status, _pid, _module_info, info} = :sys.get_status(pid)

      # The status info contains the supervisor state which includes the strategy.
      # We inspect the full status output and check for :one_for_one.
      status_string = inspect(info)
      assert status_string =~ "one_for_one"
    end

    test "entity store is running" do
      assert pid = Process.whereis(PrismaticDd.Entity.Store)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "graph store is running" do
      assert pid = Process.whereis(PrismaticDd.Graph.Store)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "case store is running" do
      assert pid = Process.whereis(PrismaticDd.Case.Store)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "session registry is running" do
      assert pid = Process.whereis(PrismaticDd.SessionRegistry)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "session supervisor (dynamic) is running" do
      assert pid = Process.whereis(PrismaticDd.SessionSupervisor)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "supervisor has expected number of children" do
      children = Supervisor.which_children(PrismaticDd.Supervisor)

      # Application defines 5 children:
      # Entity.Store, Graph.Store, Case.Store, SessionRegistry, SessionSupervisor
      assert length(children) == 5
    end

    test "all supervisor children are running" do
      children = Supervisor.which_children(PrismaticDd.Supervisor)

      Enum.each(children, fn {_id, pid, _type, _modules} ->
        assert is_pid(pid), "Expected child to have a pid, got: #{inspect(pid)}"
        assert Process.alive?(pid)
      end)
    end
  end

  describe "start/2 idempotency" do
    test "application is already started so ensure_all_started succeeds" do
      assert {:ok, []} = Elixir.Application.ensure_all_started(:prismatic_dd)
    end
  end
end
