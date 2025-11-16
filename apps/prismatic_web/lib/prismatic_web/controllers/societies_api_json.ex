defmodule PrismaticWeb.SocietiesApiJSON do
  @moduledoc """
  JSON rendering module for Societies API Controller.

  Provides JSON rendering functions for all societies API endpoints.
  """

  @doc """
  Renders a list of societies with statistics.
  """
  @spec index(term(), term()) :: term()
  def index(%{societies: societies, stats: stats}) do
    %{
      societies: Enum.map(societies, &society_json/1),
      stats: stats,
      total: length(societies)
    }
  end

  @doc """
  Renders a single society.
  """
  @spec show(term()) :: term()
  def show(%{society: society}) do
    %{
      society: society_json(society)
    }
  end

  @doc """
  Renders created society.
  """
  @spec create(term()) :: term()
  def create(%{society: society}) do
    %{
      society: society_json(society),
      message: "Society created successfully"
    }
  end

  @doc """
  Renders updated society.
  """
  @spec update(term()) :: term()
  def update(%{society: society}) do
    %{
      society: society_json(society),
      message: "Society updated successfully"
    }
  end

  @doc """
  Renders delete confirmation.
  """
  @spec delete(term()) :: term()
  def delete(%{society: society}) do
    %{
      id: society.id,
      message: "Society deleted successfully"
    }
  end

  @doc """
  Renders list of society members.
  """
  @spec members(term()) :: term()
  def members(%{members: members}) do
    %{
      members: Enum.map(members, &member_json/1),
      total: length(members)
    }
  end

  @doc """
  Renders list of society tasks.
  """
  @spec tasks(term()) :: term()
  def tasks(%{tasks: tasks}) do
    %{
      tasks: Enum.map(tasks, &task_json/1),
      total: length(tasks)
    }
  end

  # Private helper functions

  defp society_json(society) do
    %{
      id: society.id,
      name: society.name,
      type: society.type,
      description: society.description,
      status: society.status,
      goals: society.goals,
      capabilities: society.capabilities,
      configuration: society.configuration,
      metadata: society.metadata,
      total_tasks: society.total_tasks,
      completed_tasks: society.completed_tasks,
      failed_tasks: society.failed_tasks,
      avg_completion_time_ms: society.avg_completion_time_ms,
      last_active_at: society.last_active_at,
      inserted_at: society.inserted_at,
      updated_at: society.updated_at
    }
  end

  defp member_json(member) do
    %{
      id: member.id,
      society_id: member.society_id,
      agent_id: member.agent_id,
      role: member.role,
      status: member.status,
      capabilities: member.capabilities,
      configuration: member.configuration,
      tasks_completed: member.tasks_completed,
      tasks_failed: member.tasks_failed,
      contribution_score: member.contribution_score,
      joined_at: member.joined_at,
      last_active_at: member.last_active_at,
      inserted_at: member.inserted_at,
      updated_at: member.updated_at
    }
  end

  defp task_json(task) do
    %{
      id: task.id,
      society_id: task.society_id,
      title: task.title,
      description: task.description,
      status: task.status,
      priority: task.priority,
      requirements: task.requirements,
      plan: task.plan,
      result: task.result,
      assigned_members: task.assigned_members,
      dependencies: task.dependencies,
      progress_percentage: task.progress_percentage,
      estimated_duration_ms: task.estimated_duration_ms,
      actual_duration_ms: task.actual_duration_ms,
      started_at: task.started_at,
      completed_at: task.completed_at,
      inserted_at: task.inserted_at,
      updated_at: task.updated_at
    }
  end
end
