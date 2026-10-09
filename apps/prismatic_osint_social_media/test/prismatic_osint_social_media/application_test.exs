defmodule PrismaticOsintSocialMedia.ApplicationTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSocialMedia.Application, as: App

  describe "init_then_start/2" do
    test "a raising init never runs start" do
      parent = self()

      assert_raise RuntimeError, fn ->
        App.init_then_start(fn -> raise RuntimeError, "init failed" end, fn ->
          send(parent, :started)
        end)
      end

      refute_received :started
    end

    test "a non-:ok init never runs start" do
      parent = self()

      assert_raise MatchError, fn ->
        App.init_then_start(fn -> {:error, :nope} end, fn -> send(parent, :started) end)
      end

      refute_received :started
    end

    test "start runs after a successful init and its result is returned" do
      assert App.init_then_start(fn -> :ok end, fn -> {:ok, :pid} end) == {:ok, :pid}
    end
  end

  describe "start/2 (static)" do
    # Calling start/2 would start a second supervisor; read the source instead.
    defp start_body do
      path = Path.expand("../../lib/prismatic_osint_social_media/application.ex", __DIR__)
      {:ok, ast} = Code.string_to_quoted(File.read!(path))

      {_ast, bodies} =
        Macro.prewalk(ast, [], fn
          {:def, _, [{:start, _, [_, _]}, [do: body]]} = node, acc -> {node, [body | acc]}
          node, acc -> {node, acc}
        end)

      [body] = bodies
      body
    end

    defp calls(ast, name) do
      {_ast, found} =
        Macro.prewalk(ast, [], fn
          {^name, _, args} = node, acc when is_list(args) -> {node, [args | acc]}
          node, acc -> {node, acc}
        end)

      found
    end

    test "it calls init_then_start with NodeMac.init!/0 first" do
      assert [[init, start]] = calls(start_body(), :init_then_start)
      assert Macro.to_string(init) == "&NodeMac.init!/0"

      # Supervisor.start_link happens only inside the start function.
      assert Macro.to_string(start) =~ "Supervisor.start_link"
      refute Macro.to_string(start_body()) =~ ~r/^Supervisor\.start_link/m
    end

    test "Supervisor.start_link is not called outside init_then_start" do
      [[_init, start]] = calls(start_body(), :init_then_start)

      outside =
        Macro.prewalk(start_body(), fn
          ^start -> :start_fun
          node -> node
        end)

      refute Macro.to_string(outside) =~ "Supervisor.start_link"
    end
  end
end
