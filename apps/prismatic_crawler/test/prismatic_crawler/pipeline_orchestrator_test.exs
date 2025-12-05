defmodule PrismaticCrawler.PipelineOrchestratorTest do
  use ExUnit.Case, async: true

  alias PrismaticCrawler.PipelineOrchestrator

  describe "module exists" do
    test "PipelineOrchestrator module is defined" do
      assert Code.ensure_loaded?(PipelineOrchestrator)
    end
  end
end
