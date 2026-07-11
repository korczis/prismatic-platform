defmodule Mix.Tasks.PromptLibrary.RenderTest do
  use ExUnit.Case, async: false

  alias Prismatic.PromptLibrary.Error

  defmodule Stub do
    @moduledoc false
    def render(ref, variables, opts) do
      fun = Application.fetch_env!(:prismatic, :render_impl)
      fun.(ref, variables, opts)
    end
  end

  setup do
    prev_shell = Mix.shell()
    prev_mod = Application.get_env(:prismatic, :prompt_library_module)
    Mix.shell(Mix.Shell.Process)
    Application.put_env(:prismatic, :prompt_library_module, Stub)

    on_exit(fn ->
      Mix.shell(prev_shell)

      if prev_mod,
        do: Application.put_env(:prismatic, :prompt_library_module, prev_mod),
        else: Application.delete_env(:prismatic, :prompt_library_module)

      Application.delete_env(:prismatic, :render_impl)
    end)

    :ok
  end

  defp shell_output, do: collect([])

  defp collect(acc) do
    receive do
      {:mix_shell, _kind, [msg]} -> collect([msg | acc])
    after
      0 -> acc |> Enum.reverse() |> Enum.join("\n")
    end
  end

  test "renders messages (human) and exits 0" do
    Application.put_env(:prismatic, :render_impl, fn "p", %{"name" => "Ann"}, [] ->
      {:ok, [%{role: :system, content: "sys"}, %{role: :user, content: "hi Ann"}]}
    end)

    assert :ok = Mix.Tasks.PromptLibrary.Render.run(["p", "--var", "name=Ann"])
    out = shell_output()
    assert out =~ "[system]"
    assert out =~ "hi Ann"
  end

  test "--json emits valid JSON message list" do
    Application.put_env(:prismatic, :render_impl, fn _ref, _vars, _opts ->
      {:ok, [%{role: :user, content: "x"}]}
    end)

    assert :ok = Mix.Tasks.PromptLibrary.Render.run(["p", "--json"])

    assert {:ok,
            %{"ok" => true, "data" => %{"messages" => [%{"role" => "user", "content" => "x"}]}}} =
             Jason.decode(shell_output())
  end

  test "--variables file is loaded and --var overrides file values" do
    dir = System.tmp_dir!()
    path = Path.join(dir, "render_vars_#{System.unique_integer([:positive])}.json")
    File.write!(path, ~s({"a": "from_file", "b": "keep"}))
    on_exit(fn -> File.rm_rf(path) end)

    Application.put_env(:prismatic, :render_impl, fn _ref, vars, _opts ->
      send(self(), {:vars, vars})
      {:ok, []}
    end)

    Mix.Tasks.PromptLibrary.Render.run(["p", "--variables", path, "--var", "a=override"])
    assert_received {:vars, %{"a" => "override", "b" => "keep"}}
  end

  test "missing SLUG argument exits 2" do
    assert {:shutdown, 2} = catch_exit(Mix.Tasks.PromptLibrary.Render.run([]))
  end

  test "malformed --var exits 2 without crashing" do
    assert {:shutdown, 2} =
             catch_exit(Mix.Tasks.PromptLibrary.Render.run(["p", "--var", "broken"]))

    assert shell_output() =~ "malformed --var"
  end

  test "variables file not found exits 2 with a friendly message" do
    assert {:shutdown, 2} =
             catch_exit(Mix.Tasks.PromptLibrary.Render.run(["p", "--variables", "/nope/x.json"]))

    assert shell_output() =~ "not found"
  end

  test "malformed variables JSON file exits 2" do
    dir = System.tmp_dir!()
    path = Path.join(dir, "bad_#{System.unique_integer([:positive])}.json")
    File.write!(path, "{oops")
    on_exit(fn -> File.rm_rf(path) end)

    assert {:shutdown, 2} =
             catch_exit(Mix.Tasks.PromptLibrary.Render.run(["p", "--variables", path]))
  end

  test "variable-validation error prints per-variable details and exits 4" do
    Application.put_env(:prismatic, :render_impl, fn _ref, _vars, _opts ->
      {:error,
       Error.new(:missing_variable, "variable validation failed",
         details: %{
           errors: [%{name: "ico", message: "is required"}, %{name: "name", message: "too short"}]
         }
       )}
    end)

    assert {:shutdown, 4} = catch_exit(Mix.Tasks.PromptLibrary.Render.run(["p"]))
    out = shell_output()
    assert out =~ "ico: is required"
    assert out =~ "name: too short"
  end

  test "--json error envelope is valid JSON on validation failure" do
    Application.put_env(:prismatic, :render_impl, fn _ref, _vars, _opts ->
      {:error,
       Error.new(:missing_variable, "bad", details: %{errors: [%{name: "x", message: "req"}]})}
    end)

    assert {:shutdown, 4} = catch_exit(Mix.Tasks.PromptLibrary.Render.run(["p", "--json"]))

    assert {:ok, %{"ok" => false, "error" => %{"code" => "missing_variable"}}} =
             Jason.decode(shell_output())
  end

  test "--version is threaded into render opts" do
    Application.put_env(:prismatic, :render_impl, fn _ref, _vars, opts ->
      send(self(), {:opts, opts})
      {:ok, []}
    end)

    Mix.Tasks.PromptLibrary.Render.run(["p", "--version", "2.0.0"])
    assert_received {:opts, [version: "2.0.0"]}
  end
end
