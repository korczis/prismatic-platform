defmodule PrismaticQualityIntelligence.ApplicationTest do
  @moduledoc """
  Pins the supervision order that #2126 depends on: the orchestrator runs every quality-gate
  run under `PrismaticQualityIntelligence.TaskSupervisor`, so that supervisor must already
  be running when the orchestrator starts, and must stop after it.
  """

  use ExUnit.Case, async: true

  alias PrismaticQualityIntelligence.Application, as: QIApp

  defp child_id({Task.Supervisor, opts}), do: {Task.Supervisor, Keyword.fetch!(opts, :name)}
  defp child_id({module, _args}), do: module

  test "the gate-run task supervisor starts before the orchestrator" do
    ids = Enum.map(QIApp.children(), &child_id/1)

    task_supervisor =
      Enum.find_index(
        ids,
        &(&1 == {Task.Supervisor, PrismaticQualityIntelligence.TaskSupervisor})
      )

    orchestrator = Enum.find_index(ids, &(&1 == PrismaticQualityIntelligence))

    assert is_integer(task_supervisor)
    assert is_integer(orchestrator)
    assert task_supervisor < orchestrator
  end

  test "the orchestrator uses the supervisor the application starts" do
    # The reap continue is not run here, so the application's supervisor is not touched.
    {:ok, state, {:continue, :reap_orphaned_gate_runs}} =
      PrismaticQualityIntelligence.init(scheduled_evolution_enabled: false)

    assert_received :initialize_subsystems

    assert state.config.task_supervisor == PrismaticQualityIntelligence.TaskSupervisor
  end
end
