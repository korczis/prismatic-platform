defmodule SparklineWeb.Api.V1.AnalysisView do
  @moduledoc """
  View for rendering analysis JSON responses.
  """

  def render("canonical.json", %{analysis: analysis}) do
    # Return the result_data directly as the canonical JSON response
    analysis.result_data
  end
end
