defmodule PrismaticDarkWeb.LearningController do
  @moduledoc """
  Controller for learning progress API endpoints.
  EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE
  """
  use PrismaticDarkWeb, :controller

  def progress(conn, _params) do
    json(conn, %{
      status: "success",
      progress: %{
        completed_lessons: 0,
        total_lessons: 10,
        current_module: "introduction"
      },
      message: "Learning progress retrieved"
    })
  end

  def complete_lesson(conn, _params) do
    json(conn, %{
      status: "success",
      message: "Lesson marked as complete"
    })
  end
end
