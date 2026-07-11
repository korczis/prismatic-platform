defmodule Mix.Tasks.PromptLibrary.ListTest do
  # async: false — overrides the :prompt_library_module application env.
  use ExUnit.Case, async: false

  alias Prismatic.PromptLibrary.Error

  defmodule Stub do
    @moduledoc false
    def list(filters, pagination) do
      fun = Application.fetch_env!(:prismatic, :list_impl)
      fun.(filters, pagination)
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

      Application.delete_env(:prismatic, :list_impl)
    end)

    :ok
  end

  defp def_struct(attrs) do
    base = %{
      __struct__: Prismatic.PromptLibrary.Definition,
      id: "id",
      slug: "slug",
      name: "Name",
      description: nil,
      category: "cat",
      tags: [],
      status: "active",
      visibility: "private",
      owner_id: nil,
      tenant_id: nil,
      default_version_id: nil,
      inserted_at: ~U[2026-07-10 12:00:00.000000Z],
      updated_at: ~U[2026-07-10 12:00:00.000000Z]
    }

    Map.merge(base, attrs)
  end

  defp shell_output do
    collect([])
  end

  defp collect(acc) do
    receive do
      {:mix_shell, _kind, [msg]} -> collect([msg | acc])
    after
      0 -> acc |> Enum.reverse() |> Enum.join("\n")
    end
  end

  test "human output renders an aligned table and exits 0" do
    Application.put_env(:prismatic, :list_impl, fn _f, _p ->
      {:ok,
       %{
         items: [def_struct(%{slug: "a", name: "Alpha"}), def_struct(%{slug: "bb", name: "Beta"})],
         total: 2
       }}
    end)

    assert :ok = Mix.Tasks.PromptLibrary.List.run([])
    out = shell_output()
    assert out =~ "SLUG"
    assert out =~ "Alpha"
    assert out =~ "Showing 2 of 2"
  end

  test "empty result set prints a friendly message" do
    Application.put_env(:prismatic, :list_impl, fn _f, _p -> {:ok, %{items: [], total: 0}} end)
    assert :ok = Mix.Tasks.PromptLibrary.List.run([])
    assert shell_output() =~ "No prompt definitions found."
  end

  test "--json emits valid JSON success envelope" do
    Application.put_env(:prismatic, :list_impl, fn _f, _p ->
      {:ok, %{items: [def_struct(%{slug: "a"})], total: 1}}
    end)

    assert :ok = Mix.Tasks.PromptLibrary.List.run(["--json"])

    assert {:ok, %{"ok" => true, "data" => %{"items" => [%{"slug" => "a"}], "total" => 1}}} =
             Jason.decode(shell_output())
  end

  test "filters and pagination are threaded to the facade" do
    Application.put_env(:prismatic, :list_impl, fn filters, pagination ->
      send(self(), {:got, filters, pagination})
      {:ok, %{items: [], total: 0}}
    end)

    Mix.Tasks.PromptLibrary.List.run([
      "--status",
      "active",
      "--category",
      "osint",
      "--tag",
      "a",
      "--tag",
      "b",
      "--limit",
      "10",
      "--offset",
      "5"
    ])

    assert_received {:got, %{status: "active", category: "osint", tags: ["a", "b"]},
                     %{limit: 10, offset: 5}}
  end

  test "domain error prints message and exits with mapped non-zero code" do
    Application.put_env(:prismatic, :list_impl, fn _f, _p ->
      {:error, Error.new(:conflict, "boom")}
    end)

    assert {:shutdown, 5} = catch_exit(Mix.Tasks.PromptLibrary.List.run([]))
    assert shell_output() =~ "boom"
  end

  test "--json error envelope is valid JSON and still exits non-zero" do
    Application.put_env(:prismatic, :list_impl, fn _f, _p ->
      {:error, Error.new(:not_found, "missing", details: %{slug: "x"})}
    end)

    assert {:shutdown, 3} = catch_exit(Mix.Tasks.PromptLibrary.List.run(["--json"]))

    assert {:ok,
            %{
              "ok" => false,
              "error" => %{
                "code" => "not_found",
                "message" => "missing",
                "details" => %{"slug" => "x"}
              }
            }} =
             Jason.decode(shell_output())
  end
end
