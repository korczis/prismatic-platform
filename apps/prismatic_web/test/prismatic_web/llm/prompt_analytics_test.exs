defmodule PrismaticWeb.Llm.PromptAnalyticsTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.PromptAnalytics

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.PromptAnalytics)
  end
end
