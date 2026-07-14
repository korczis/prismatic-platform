defmodule Mix.Tasks.PromptLibrary.PublishTest do
  use ExUnit.Case, async: false

  alias Prismatic.PromptLibrary.Error

  defmodule Stub do
    @moduledoc false
    def publish(ref, version_ref, ctx), do: dispatch(:publish, [ref, version_ref, ctx])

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

      Application.delete_env(:prismatic, :stub_impl_publish)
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

  test "publish returns updated definition and exits 0" do
    put_impl(:publish, fn "slug", "1.0.0", ctx ->
      assert is_map(ctx)
      {:ok, def_struct(%{default_version_id: "v-2"})}
    end)

    assert :ok = Mix.Tasks.PromptLibrary.Publish.run(["slug", "1.0.0"])
    assert shell_output() =~ "Published"
  end

  test "publish --json emits valid JSON" do
    put_impl(:publish, fn _r, _v, _c -> {:ok, def_struct()} end)
    assert :ok = Mix.Tasks.PromptLibrary.Publish.run(["slug", "1.0.0", "--json"])

    assert {:ok, %{"ok" => true, "data" => %{"definition" => %{"slug" => "slug"}}}} =
             Jason.decode(shell_output())
  end

  test "publish missing VERSION exits 2" do
    assert {:shutdown, 2} = catch_exit(Mix.Tasks.PromptLibrary.Publish.run(["slug"]))
  end

  test "publish invalid transition exits 5" do
    put_impl(:publish, fn _r, _v, _c ->
      {:error, Error.new(:invalid_status_transition, "cannot")}
    end)

    assert {:shutdown, 5} = catch_exit(Mix.Tasks.PromptLibrary.Publish.run(["slug", "1.0.0"]))
  end
end
