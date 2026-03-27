# TACH:EXEMPT - Testing doctrine infrastructure
defmodule PrismaticDoctrineTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Tests for PrismaticDoctrine compile-time enforcement.
  """

  describe "module loading" do
    test "PrismaticDoctrine is loadable" do
      assert Code.ensure_loaded?(PrismaticDoctrine)
    end

    test "Compiler module is loadable" do
      assert Code.ensure_loaded?(PrismaticDoctrine.Compiler)
    end
  end

  describe "docs pillar enforcement" do
    test "module with full docs compiles cleanly" do
      code = """
      defmodule TestFullDocs#{:rand.uniform(99999)} do
        use PrismaticDoctrine, pillars: [:docs]

        @moduledoc "A documented module."

        @doc "Public function with doc."
        @spec greet(String.t()) :: String.t()
        def greet(name), do: "Hello, " <> name
      end
      """

      assert Code.compile_string(code)
    end

    test "module compiles with only docs pillar" do
      code = """
      defmodule TestDocsPillar#{:rand.uniform(99999)} do
        use PrismaticDoctrine, pillars: [:docs]
        @moduledoc "Test module."
        @doc "Test function."
        def test_fn, do: :ok
      end
      """

      assert Code.compile_string(code)
    end
  end

  describe "skip_function?/1 via Compiler" do
    test "skips OTP callbacks" do
      # These modules should not warn about init/1, handle_call/3, etc.
      code = """
      defmodule TestOTPCallbacks#{:rand.uniform(99999)} do
        use PrismaticDoctrine, pillars: [:docs]
        use GenServer

        @moduledoc "GenServer with callbacks."

        @impl true
        def init(state), do: {:ok, state}

        @impl true
        def handle_call(:ping, _from, state), do: {:reply, :pong, state}
      end
      """

      assert Code.compile_string(code)
    end
  end

  describe "default pillars" do
    test "defaults to docs pillar" do
      code = """
      defmodule TestDefaultPillar#{:rand.uniform(99999)} do
        use PrismaticDoctrine
        @moduledoc "Module with default pillars."
        @doc "Function."
        def func, do: :ok
      end
      """

      assert Code.compile_string(code)
    end
  end
end
