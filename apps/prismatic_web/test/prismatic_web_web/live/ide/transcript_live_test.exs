defmodule PrismaticWeb.IdeLive.TranscriptTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.IdeLive.Transcript)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.IdeLive.Transcript, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.IdeLive.Transcript, :render, 1)
    end
  end
end
