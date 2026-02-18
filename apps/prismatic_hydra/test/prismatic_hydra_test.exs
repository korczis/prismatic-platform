defmodule PrismaticHydraTest do
  use ExUnit.Case, async: true

  describe "version/0" do
    test "returns a version string" do
      version = PrismaticHydra.version()
      assert is_binary(version)
      assert String.length(version) > 0
    end
  end

  describe "status/0" do
    test "returns status map with expected keys" do
      status = PrismaticHydra.status()
      assert is_map(status)
      assert Map.has_key?(status, :version)
      assert Map.has_key?(status, :adapter_registry)
      assert Map.has_key?(status, :schedule_policies)
      assert Map.has_key?(status, :pipeline_status)
      assert Map.has_key?(status, :change_detector)
      assert Map.has_key?(status, :dead_letter)
      assert Map.has_key?(status, :backpressure)
    end

    test "pipeline status is ready" do
      %{pipeline_status: pipeline_status} = PrismaticHydra.status()
      assert pipeline_status == :ready
    end

    test "schedule_policies lists configured categories" do
      %{schedule_policies: policies} = PrismaticHydra.status()
      assert is_list(policies)
      assert :czech in policies
      assert :global in policies
      assert :sanctions in policies
    end

    test "change_detector returns stats" do
      %{change_detector: detector} = PrismaticHydra.status()
      assert is_map(detector)
      assert Map.has_key?(detector, :total_fingerprints)
    end

    test "dead_letter returns stats" do
      %{dead_letter: dl} = PrismaticHydra.status()
      assert is_map(dl)
      assert Map.has_key?(dl, :total_entries)
    end

    test "backpressure returns status" do
      %{backpressure: bp} = PrismaticHydra.status()
      assert is_map(bp)
    end
  end
end
