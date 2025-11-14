defmodule Prismatic.DataCase do
  @moduledoc """
  This module defines the setup for tests requiring
  access to the application's data layer.

  You may define functions here to be used as helpers in
  your tests.

  Finally, if the test case interacts with the database,
  we enable the SQL sandbox, so changes done to the database
  are reverted at the end of every test. If you are using
  PostgreSQL, you can even run database tests asynchronously
  by setting `use Prismatic.DataCase, async: true`, although
  this option is not recommended for other databases.
  """

  use ExUnit.CaseTemplate

  alias Ecto.Adapters.SQL.Sandbox

  using do
    quote do
      alias Prismatic.Repo

      import Ecto
      import Ecto.Changeset
      import Ecto.Query
      import Prismatic.DataCase
    end
  end

  setup tags do
    pid = Prismatic.DataCase.setup_sandbox(tags)

    # For integration tests, install automatic allowance for spawned processes
    # This fixes DBConnection.OwnershipError for GenServers started during tests
    if tags[:integration] || tags[:allow_spawned] do
      # Install a polling task that grants sandbox access to new processes
      # This handles RunCoordinators that start AFTER setup completes
      ref = make_ref()

      task_pid =
        spawn_link(fn ->
          auto_allow_loop(pid, ref)
        end)

      on_exit(fn ->
        send(task_pid, {:stop, ref})
      end)
    end

    :ok
  end

  # Polling loop that automatically grants sandbox access to new processes
  defp auto_allow_loop(owner_pid, ref) do
    receive do
      {:stop, ^ref} -> :ok
    after
      # Check every 50ms for new processes
      50 ->
        # Allow any new RunCoordinator processes
        Registry.select(Prismatic.Investigations.Registry, [
          {{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2"}}]}
        ])
        |> Enum.each(fn {_run_id, pid} ->
          if Process.alive?(pid) do
            try do
              Sandbox.allow(Prismatic.Repo, owner_pid, pid)
            rescue
              # Already allowed or process died
              _ -> :ok
            end
          end
        end)

        auto_allow_loop(owner_pid, ref)
    end
  end

  @doc """
  Sets up the sandbox based on the test tags.

  For tests tagged with `:allow_spawned`, uses shared sandbox mode to allow
  spawned processes (like GenServers in supervisors) to access the database.

  Returns the owner PID for allowance grants.
  """
  def setup_sandbox(tags) do
    # Use shared mode for integration tests that spawn processes
    # Default to non-async (shared mode) if :async tag not present
    is_async = Map.get(tags, :async, false)
    allow_spawned = Map.get(tags, :allow_spawned, false)
    is_integration = Map.get(tags, :integration, false)

    shared_mode = not is_async or allow_spawned or is_integration

    # GOLF PHASE 3 FIX: Retry Sandbox.start_owner! to handle Repo registration race
    # The Repo may not be fully registered in Ecto.Repo.Registry when tests start
    # Retry up to 20 times with 100ms delays (max 2000ms wait)
    # Longer timeout needed for slow CI environments and parallel test runs
    pid =
      Enum.reduce_while(1..20, nil, fn attempt, _acc ->
        try do
          owner_pid = Sandbox.start_owner!(Prismatic.Repo, shared: shared_mode)
          {:halt, owner_pid}
        rescue
          error in [RuntimeError, ArgumentError] ->
            if attempt < 20 do
              Process.sleep(100)
              {:cont, nil}
            else
              reraise error, __STACKTRACE__
            end
        end
      end)

    on_exit(fn -> Sandbox.stop_owner(pid) end)

    # For integration tests, also set sandbox mode to shared explicitly
    if is_integration or allow_spawned do
      Sandbox.mode(Prismatic.Repo, {:shared, self()})
    end

    pid
  end

  @doc """
  Allows spawned processes to access the database sandbox.

  Grants sandbox access to known GenServers that may be started during tests:
  - RunCoordinator instances (via Investigations.Registry)
  - PhaseExecutor processes
  - ReportBuilder processes
  - Any other dynamically spawned database workers
  """
  def allow_spawned_processes(owner_pid) do
    # Allow the test process itself
    Sandbox.allow(Prismatic.Repo, owner_pid, self())

    # Allow Investigations Registry processes (RunCoordinator instances)
    case Process.whereis(Prismatic.Investigations.Registry) do
      nil -> :ok
      registry_pid -> Sandbox.allow(Prismatic.Repo, owner_pid, registry_pid)
    end

    # Allow any RunCoordinator processes already running
    # RunCoordinators are registered in Prismatic.Investigations.Registry
    Registry.select(Prismatic.Investigations.Registry, [
      {{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2"}}]}
    ])
    |> Enum.each(fn {_run_id, pid} ->
      if Process.alive?(pid) do
        Sandbox.allow(Prismatic.Repo, owner_pid, pid)
      end
    end)

    :ok
  end

  @doc """
  Allows a specific process (like a RunCoordinator) to access the database sandbox.

  Use this after starting GenServers in tests that need database access.

  ## Example

      {:ok, pid} = Supervisor.start_run_coordinator(run.id)
      allow_process(pid)
  """
  def allow_process(pid) when is_pid(pid) do
    # Get the current test's sandbox owner
    owner_pid = self()
    Sandbox.allow(Prismatic.Repo, owner_pid, pid)
    :ok
  end

  @doc """
  A helper that transforms changeset errors into a map of messages.

      assert {:error, changeset} = Accounts.create_user(%{password: "short"})
      assert "password is too short" in errors_on(changeset).password
      assert %{password: ["password is too short"]} = errors_on(changeset)

  """
  def errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
