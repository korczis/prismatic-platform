defmodule PrismaticReSources.ApplicationTest do
  @moduledoc """
  Tests for `PrismaticReSources.Application`.

  The real-estate sources are stateless HTTP clients, so the supervision tree
  starts with an empty child list. These tests assert the OTP application is
  running, exposes a valid `start/2`, and supervises no children — without
  starting a second instance that would collide with the running app.
  """

  use ExUnit.Case, async: false

  test "the OTP application is started in the test environment" do
    started = Enum.map(Application.started_applications(), fn {app, _desc, _vsn} -> app end)
    assert :prismatic_re_sources in started
  end

  test "the named supervisor is alive" do
    pid = Process.whereis(PrismaticReSources.Supervisor)
    assert is_pid(pid)
    assert Process.alive?(pid)
  end

  test "the supervision tree has no children (stateless sources)" do
    assert Supervisor.which_children(PrismaticReSources.Supervisor) == []
    assert Supervisor.count_children(PrismaticReSources.Supervisor).active == 0
  end

  test "start/2 returns already_started when the app is running" do
    # The umbrella test boots the app, so a second start must not spawn a
    # duplicate supervisor — it returns the running pid via {:error, {:already_started, _}}.
    running = Process.whereis(PrismaticReSources.Supervisor)

    assert {:error, {:already_started, ^running}} =
             PrismaticReSources.Application.start(:normal, [])
  end

  test "start/2 is exported with the OTP Application arity" do
    assert function_exported?(PrismaticReSources.Application, :start, 2)
  end
end
