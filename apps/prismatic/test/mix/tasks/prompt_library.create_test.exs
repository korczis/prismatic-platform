defmodule Mix.Tasks.PromptLibrary.CreateTest do
  use ExUnit.Case, async: false

  alias Prismatic.PromptLibrary.Error

  defmodule Stub do
    @moduledoc false
    def create_definition(attrs, ctx), do: dispatch(:create_definition, [attrs, ctx])
    def create_version(ref, attrs, ctx), do: dispatch(:create_version, [ref, attrs, ctx])

    defp dispatch(key, args) do
      fun = Application.fetch_env!(:prismatic, :"create_impl_#{key}")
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

      Application.delete_env(:prismatic, :create_impl_create_definition)
      Application.delete_env(:prismatic, :create_impl_create_version)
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

  defp write_spec(contents) do
    dir = System.tmp_dir!()
    path = Path.join(dir, "spec_#{System.unique_integer([:positive])}.json")
    File.write!(path, contents)
    on_exit(fn -> File.rm_rf(path) end)
    path
  end

  defp def_struct(slug) do
    %{
      __struct__: Prismatic.PromptLibrary.Definition,
      id: "id-1",
      slug: slug,
      name: "N",
      description: nil,
      category: "cat",
      tags: [],
      status: "draft",
      visibility: "private",
      owner_id: nil,
      tenant_id: nil,
      default_version_id: nil,
      inserted_at: ~U[2026-07-10 12:00:00.000000Z],
      updated_at: ~U[2026-07-10 12:00:00.000000Z]
    }
  end

  defp ver_struct do
    %{
      __struct__: Prismatic.PromptLibrary.Version,
      id: "v-1",
      prompt_definition_id: "id-1",
      version: "1.0.0",
      schema_version: 1,
      system_template: nil,
      developer_template: nil,
      user_template: "hi",
      assistant_prefill_template: nil,
      variable_schema: %{},
      defaults: %{},
      execution_defaults: %{},
      output_contract: nil,
      examples: [],
      changelog: nil,
      content_hash: nil,
      state: "draft",
      published_at: nil,
      published_by: nil,
      inserted_at: ~U[2026-07-10 12:00:00.000000Z]
    }
  end

  test "--dry-run validates shape and does NOT call the facade" do
    path =
      write_spec(
        ~s({"definition": {"name": "N", "category": "c"}, "version": {"user_template": "hi"}})
      )

    # Deliberately configure impls that would fail the test if invoked.
    Application.put_env(:prismatic, :create_impl_create_definition, fn _a, _c ->
      flunk("create_definition should not be called during --dry-run")
    end)

    assert :ok = Mix.Tasks.PromptLibrary.Create.run(["my-slug", "--spec", path, "--dry-run"])
    out = shell_output()
    assert out =~ "[dry-run]"
    assert out =~ "my-slug"
  end

  test "--dry-run --json emits valid JSON with the positional slug injected" do
    path =
      write_spec(
        ~s({"definition": {"name": "N", "category": "c"}, "version": {"user_template": "hi"}})
      )

    assert :ok =
             Mix.Tasks.PromptLibrary.Create.run([
               "my-slug",
               "--spec",
               path,
               "--dry-run",
               "--json"
             ])

    assert {:ok,
            %{
              "ok" => true,
              "data" => %{
                "dry_run" => true,
                "would_create" => %{"definition" => %{"slug" => "my-slug"}}
              }
            }} =
             Jason.decode(shell_output())
  end

  test "creates definition then version and exits 0" do
    path =
      write_spec(
        ~s({"definition": {"name": "N", "category": "c"}, "version": {"user_template": "hi"}})
      )

    Application.put_env(:prismatic, :create_impl_create_definition, fn attrs, _ctx ->
      assert attrs["slug"] == "my-slug"
      {:ok, def_struct("my-slug")}
    end)

    Application.put_env(:prismatic, :create_impl_create_version, fn ref, _attrs, _ctx ->
      assert ref == "my-slug"
      {:ok, ver_struct()}
    end)

    assert :ok = Mix.Tasks.PromptLibrary.Create.run(["my-slug", "--spec", path])
    assert shell_output() =~ "Created draft definition"
  end

  test "--json success envelope contains definition and version" do
    path =
      write_spec(
        ~s({"definition": {"name": "N", "category": "c"}, "version": {"user_template": "hi"}})
      )

    Application.put_env(:prismatic, :create_impl_create_definition, fn _a, _c ->
      {:ok, def_struct("my-slug")}
    end)

    Application.put_env(:prismatic, :create_impl_create_version, fn _r, _a, _c ->
      {:ok, ver_struct()}
    end)

    assert :ok = Mix.Tasks.PromptLibrary.Create.run(["my-slug", "--spec", path, "--json"])

    assert {:ok,
            %{
              "ok" => true,
              "data" => %{
                "definition" => %{"slug" => "my-slug"},
                "version" => %{"version" => "1.0.0"}
              }
            }} =
             Jason.decode(shell_output())
  end

  test "missing --spec exits 2" do
    assert {:shutdown, 2} = catch_exit(Mix.Tasks.PromptLibrary.Create.run(["my-slug"]))
  end

  test "missing SLUG exits 2" do
    assert {:shutdown, 2} = catch_exit(Mix.Tasks.PromptLibrary.Create.run(["--spec", "x.json"]))
  end

  test "invalid spec shape (missing version key) exits 2" do
    path = write_spec(~s({"definition": {"name": "N"}}))
    assert {:shutdown, 2} = catch_exit(Mix.Tasks.PromptLibrary.Create.run(["s", "--spec", path]))
    assert shell_output() =~ "definition"
  end

  test "malformed spec JSON exits 2" do
    path = write_spec("{bad")
    assert {:shutdown, 2} = catch_exit(Mix.Tasks.PromptLibrary.Create.run(["s", "--spec", path]))
  end

  test "facade error on create_definition exits with mapped code" do
    path =
      write_spec(
        ~s({"definition": {"name": "N", "category": "c"}, "version": {"user_template": "hi"}})
      )

    Application.put_env(:prismatic, :create_impl_create_definition, fn _a, _c ->
      {:error, Error.new(:conflict, "slug taken")}
    end)

    assert {:shutdown, 5} = catch_exit(Mix.Tasks.PromptLibrary.Create.run(["s", "--spec", path]))
    assert shell_output() =~ "slug taken"
  end
end
