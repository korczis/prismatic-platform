defmodule PrismaticInfluence.ApplicationTest do
  use ExUnit.Case, async: true

  describe "PrismaticInfluence.Application" do
    test "module exists and implements Application behaviour" do
      assert {:module, PrismaticInfluence.Application} =
               Code.ensure_loaded(PrismaticInfluence.Application)

      behaviours =
        PrismaticInfluence.Application.__info__(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert Application in behaviours
    end
  end

  describe "GenServer modules exist and can be started" do
    test "Ethics.Server module is loaded" do
      assert {:module, PrismaticInfluence.Ethics.Server} =
               Code.ensure_loaded(PrismaticInfluence.Ethics.Server)
    end

    test "Meter.Server module is loaded" do
      assert {:module, PrismaticInfluence.Meter.Server} =
               Code.ensure_loaded(PrismaticInfluence.Meter.Server)
    end

    test "DiscourseAnalyzer.Server module is loaded" do
      assert {:module, PrismaticInfluence.DiscourseAnalyzer.Server} =
               Code.ensure_loaded(PrismaticInfluence.DiscourseAnalyzer.Server)
    end

    test "Effectiveness.Server module is loaded" do
      assert {:module, PrismaticInfluence.Effectiveness.Server} =
               Code.ensure_loaded(PrismaticInfluence.Effectiveness.Server)
    end

    test "BehavioralTracker.Server module is loaded" do
      assert {:module, PrismaticInfluence.BehavioralTracker.Server} =
               Code.ensure_loaded(PrismaticInfluence.BehavioralTracker.Server)
    end

    test "ManipulationDetector.Server module is loaded" do
      assert {:module, PrismaticInfluence.ManipulationDetector.Server} =
               Code.ensure_loaded(PrismaticInfluence.ManipulationDetector.Server)
    end

    test "Ethics.Server starts with initial state" do
      assert {:ok, pid} = PrismaticInfluence.Ethics.Server.start_link(name: :"ethics_test_#{:rand.uniform(999_999)}")
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "Meter.Server starts with initial state" do
      assert {:ok, pid} = PrismaticInfluence.Meter.Server.start_link(name: :"meter_test_#{:rand.uniform(999_999)}")
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "DiscourseAnalyzer.Server starts with initial state" do
      assert {:ok, pid} = PrismaticInfluence.DiscourseAnalyzer.Server.start_link(name: :"discourse_test_#{:rand.uniform(999_999)}")
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "Effectiveness.Server starts with initial state" do
      assert {:ok, pid} = PrismaticInfluence.Effectiveness.Server.start_link(name: :"effectiveness_test_#{:rand.uniform(999_999)}")
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "BehavioralTracker.Server starts with initial state" do
      assert {:ok, pid} = PrismaticInfluence.BehavioralTracker.Server.start_link(name: :"behavioral_test_#{:rand.uniform(999_999)}")
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "ManipulationDetector.Server starts with initial state" do
      assert {:ok, pid} = PrismaticInfluence.ManipulationDetector.Server.start_link(name: :"manipulation_test_#{:rand.uniform(999_999)}")
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end
end
