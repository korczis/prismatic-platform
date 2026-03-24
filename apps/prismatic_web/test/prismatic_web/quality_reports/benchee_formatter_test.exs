defmodule PrismaticWeb.QualityReports.BencheeFormatterTest do
  @moduledoc "Tests for BencheeFormatter - Benchee result capture for QualityReports.Store."
  use ExUnit.Case, async: true

  alias PrismaticWeb.QualityReports.BencheeFormatter

  describe "format/2" do
    test "returns the suite unchanged" do
      suite = %{scenarios: []}
      assert BencheeFormatter.format(suite, []) == suite
    end
  end

  describe "write/2" do
    test "returns the suite unchanged" do
      suite = %{scenarios: []}
      assert BencheeFormatter.write(suite, []) == suite
    end
  end
end
