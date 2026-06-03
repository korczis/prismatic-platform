defmodule PrismaticWeb.Security.DomainDetectorTest do
  use ExUnit.Case, async: true

  test "domain_detector module exists" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.DomainDetector)
  end
end
