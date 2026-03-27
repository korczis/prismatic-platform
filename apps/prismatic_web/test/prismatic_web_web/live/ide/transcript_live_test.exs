defmodule PrismaticWeb.IdeLive.TranscriptTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.IdeLive.Transcript

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(Transcript)
    end

    test "has mount/3 callback" do
      assert function_exported?(Transcript, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(Transcript, :render, 1)
    end
  end
end
