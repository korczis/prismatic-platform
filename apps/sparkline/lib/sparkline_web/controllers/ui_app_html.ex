defmodule SparklineWeb.UIAppHTML do
  @moduledoc """
  HTML helpers for UI App controller templates.
  """
  use SparklineWeb, :html

  # This will automatically look for templates in controllers/ui_app_html/
  embed_templates "ui_app_html/*"

  # Helper functions for the template

  def verdict_color(verdict) when is_binary(verdict) do
    cond do
      String.contains?(verdict, "✅") -> "text-green-600"
      String.contains?(verdict, "👍") -> "text-green-500"
      String.contains?(verdict, "❌") -> "text-red-600"
      String.contains?(verdict, "⚠️") -> "text-yellow-600"
      String.contains?(verdict, "🤔") -> "text-blue-600"
      true -> "text-gray-700"
    end
  end

  def verdict_color(_), do: "text-gray-700"

  def format_percentage(value) when is_number(value) do
    "#{round(value * 100)}%"
  end

  def format_percentage(_), do: "N/A"

  def format_time(%DateTime{} = dt) do
    Calendar.strftime(dt, "%I:%M %p")
  end

  def format_time(_), do: "Just now"
end
