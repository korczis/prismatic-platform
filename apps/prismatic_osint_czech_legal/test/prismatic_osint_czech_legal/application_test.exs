defmodule PrismaticOsintCzechLegal.ApplicationTest do
  @moduledoc """
  Tests for `PrismaticOsintCzechLegal.Application` (GitLab #2127, child c7).

  The application starts `PrismaticOsintCzechLegal.TaskSupervisor`, under which
  `PrismaticOsintCzechLegal.Domain` runs each adapter search. With it not running, no adapter
  is called and every source is unread with
  `{:task_supervisor_not_running, PrismaticOsintCzechLegal.TaskSupervisor}`, never `{:ok, []}`.

  Not async: the second describe block stops the task supervisor for the duration of the test
  and starts it again afterwards. ExUnit runs the async modules first, so none of them is
  running while it is stopped.
  """
  use ExUnit.Case, async: false

  alias PrismaticOsintCzechLegal.Domain

  @supervisor PrismaticOsintCzechLegal.Supervisor
  @task_supervisor PrismaticOsintCzechLegal.TaskSupervisor

  defmodule AnsweringAdapter do
    @moduledoc false
    def search(_query), do: {:ok, [%{source: :stub, data: %{ico: "12345678"}}]}
    def search_by_ico(ico), do: {:ok, [%{source: :stub, data: %{ico: ico}}]}
  end

  describe "start/2" do
    test "starts the task supervisor under the application supervisor" do
      pid = Process.whereis(@task_supervisor)
      assert is_pid(pid)

      assert Enum.any?(
               Supervisor.which_children(@supervisor),
               &match?({_id, ^pid, :supervisor, _modules}, &1)
             )

      task = Task.Supervisor.async_nolink(@task_supervisor, fn -> :answered end)
      assert Task.await(task) == :answered
    end
  end

  describe "with the task supervisor stopped" do
    setup :stop_task_supervisor

    test "every source is unread and no adapter is called" do
      sources = [
        commercial_register: AnsweringAdapter,
        isir: AnsweringAdapter,
        court_cases: AnsweringAdapter,
        executors: AnsweringAdapter
      ]

      reason = {:task_supervisor_not_running, @task_supervisor}

      assert {:ok, results} = Domain.search_all("ACME", sources: sources)

      assert results.sources_not_checked ==
               [:commercial_register, :court_cases, :executors, :isir]

      assert Enum.all?(Map.values(results.source_errors), &(&1 == reason))
      assert results.commercial_register == nil
      assert results.correlated == []

      assert {:error, {:no_source_answered, errors}} =
               Domain.search_company_by_ico("12345678", sources: sources)

      assert map_size(errors) == 4

      assert {:error, {:source_failed, :commercial_register, ^reason}} =
               Domain.get_company_profile("12345678", sources: sources)
    end
  end

  defp stop_task_supervisor(_context) do
    pid = Process.whereis(@task_supervisor)
    assert is_pid(pid)

    {child_id, ^pid, _type, _modules} =
      @supervisor
      |> Supervisor.which_children()
      |> Enum.find(&match?({_id, ^pid, _type, _modules}, &1))

    :ok = Supervisor.terminate_child(@supervisor, child_id)
    on_exit(fn -> {:ok, _pid} = Supervisor.restart_child(@supervisor, child_id) end)
    :ok
  end
end
