defmodule PrismaticCrisis.BadgeSystem do
  def get_user_badges(_user_id) do
    []
  end
  def check_new_badges(_user_id, _score, _scenario) do
    []
  end
end

defmodule PrismaticCrisis.ProgressTracker do
  def get_user_progress(_user_id) do
    %{completed: 0, total_score: 0, average_score: 0}
  end

  def record_completion(_user_id, _scenario_type, _score) do
    :ok
  end
end
