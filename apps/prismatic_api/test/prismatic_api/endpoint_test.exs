defmodule PrismaticApi.EndpointTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Regression test for code_reloading?() compilation error.

  Bug: PrismaticApi.Endpoint used code_reloading?() as a function call
  inside Plug.Parsers options, which is invalid - the macro form is only
  valid inside a standalone `if code_reloading? do ... end` block.

  Fix: Replaced with hardcoded production-safe values.
  """

  describe "endpoint module compilation regression" do
    test "PrismaticApi.Endpoint module is loaded and compiled" do
      assert Code.ensure_loaded?(PrismaticApi.Endpoint)
    end

    test "endpoint has expected plug configuration" do
      # Verify the module compiled with proper plug pipeline
      assert function_exported?(PrismaticApi.Endpoint, :call, 2)
      assert function_exported?(PrismaticApi.Endpoint, :init, 1)
    end

    test "endpoint does not use code_reloading? as runtime function in plug options" do
      source_path =
        Path.join([
          File.cwd!(),
          "apps",
          "prismatic_api",
          "lib",
          "prismatic_api",
          "endpoint.ex"
        ])

      if File.exists?(source_path) do
        source = File.read!(source_path)

        # code_reloading?() with parens as function call is invalid in plug options
        refute source =~ ~r/read_timeout:.*code_reloading\?\(\)/,
               "endpoint.ex must not use code_reloading?() as function call in plug options"

        refute source =~ ~r/read_length:.*code_reloading\?\(\)/,
               "endpoint.ex must not use code_reloading?() as function call in plug options"
      end
    end
  end
end
