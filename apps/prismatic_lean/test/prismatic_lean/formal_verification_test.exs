defmodule PrismaticLean.FormalVerificationTest do
  use ExUnit.Case, async: true

  alias PrismaticLean.Runner

  test "verify prismatic_verification project" do
    assert {:ok, _} = Runner.run()
  end
end
