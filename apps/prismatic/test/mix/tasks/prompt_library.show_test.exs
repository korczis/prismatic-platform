defmodule Mix.Tasks.PromptLibrary.ShowTest do
  use ExUnit.Case, async: false

  alias Prismatic.PromptLibrary.Error

  defmodule Stub do
    @moduledoc false
    def get(ref, opts), do: dispatch(:get, [ref, opts])
    def get_version(ref, version_ref, opts), do: dispatch(:get_version, [ref, version_ref, opts])

    defp dispatch(key, args) do
      fun = Application.fetch_env!(:prismatic, :"stub_impl_#{key}")
      apply(fun, args)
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

      for key <- [:get, :get_version] do
        Application.delete_env(:prismatic, :"stub_impl_#{key}")
      end
    end)

    :ok
  end

  defp put_impl(key, fun), do: Application.put_env(:prismatic, :"stub_impl_#{key}", fun)

  defp shell_output, do: collect([])

  defp collect(acc) do
    receive do
      {:mix_shell, _kind, [msg]} -> collect([msg | acc])
    after
      0 -> acc |> Enum.reverse() |> Enum.join("\n")
    end
  end

  defp def_struct(attrs \\ %{}) do
    Map.merge(
      %{
        __struct__: Prismatic.PromptLibrary.Definition,
        id: "id-1",
        slug: "slug",
        name: "Name",
        description: "desc",
        category: "cat",
        tags: ["t1"],
        status: "active",
        visibility: "private",
        owner_id: nil,
        tenant_id: nil,
        default_version_id: "v-1",
        inserted_at: ~U[2026-07-10 12:00:00.000000Z],
        updated_at: ~U[2026-07-10 12:00:00.000000Z]
      },
      attrs
    )
  end

  defp ver_struct do
    %{
      __struct__: Prismatic.PromptLibrary.Version,
      id: "v-1",
      prompt_definition_id: "id-1",
      version: "1.0.0",
      schema_version: 1,
      system_template: "sys",
      developer_template: nil,
      user_template: "hi {{name}}",
      assistant_prefill_template: nil,
      variable_schema: %{"name" => %{"type" => "string"}},
      defaults: %{},
      execution_defaults: %{},
      output_contract: nil,
      examples: [],
      changelog: "init",
      content_hash: "abc",
      state: "published",
      published_at: ~U[2026-07-10 12:00:00.000000Z],
      published_by: nil,
      inserted_at: ~U[2026-07-10 12:00:00.000000Z]
    }
  end

  test "show renders definition detail (human) and exits 0" do
    put_impl(:get, fn "slug", [] -> {:ok, def_struct()} end)
    assert :ok = Mix.Tasks.PromptLibrary.Show.run(["slug"])
    out = shell_output()
    assert out =~ "Definition"
    assert out =~ "slug"
  end

  test "show --json emits valid JSON" do
    put_impl(:get, fn _r, _o -> {:ok, def_struct()} end)
    assert :ok = Mix.Tasks.PromptLibrary.Show.run(["slug", "--json"])

    assert {:ok, %{"ok" => true, "data" => %{"definition" => %{"slug" => "slug"}}}} =
             Jason.decode(shell_output())
  end

  test "show --version fetches the version too" do
    put_impl(:get, fn _r, _o -> {:ok, def_struct()} end)
    put_impl(:get_version, fn "slug", "1.0.0", [] -> {:ok, ver_struct()} end)

    assert :ok = Mix.Tasks.PromptLibrary.Show.run(["slug", "--version", "1.0.0", "--json"])

    assert {:ok, %{"data" => %{"version" => %{"version" => "1.0.0"}}}} =
             Jason.decode(shell_output())
  end

  test "show missing argument exits 2" do
    assert {:shutdown, 2} = catch_exit(Mix.Tasks.PromptLibrary.Show.run([]))
  end

  test "show not-found exits 3" do
    put_impl(:get, fn _r, _o -> {:error, Error.new(:not_found, "nope")} end)
    assert {:shutdown, 3} = catch_exit(Mix.Tasks.PromptLibrary.Show.run(["slug"]))
    assert shell_output() =~ "nope"
  end
end
