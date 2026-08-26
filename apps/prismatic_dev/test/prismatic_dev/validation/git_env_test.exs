defmodule Prismatic.Dev.Validation.GitEnvTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Validation.GitEnv

  doctest GitEnv

  describe "scrubbed/0" do
    test "unsets every discovery-overriding git variable from the #1929 class" do
      names = Enum.map(GitEnv.scrubbed(), fn {name, nil} -> name end)

      for required <- ~w(GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
                         GIT_OBJECT_DIRECTORY GIT_COMMON_DIR
                         GIT_ALTERNATE_OBJECT_DIRECTORIES) do
        assert required in names, "missing scrub for #{required}"
      end
    end
  end

  describe "merged/1" do
    test "caller entries never lose the scrub list" do
      env = GitEnv.merged(%{"MIX_ENV" => "test", "FOO" => "bar"})
      assert {"GIT_DIR", nil} in env
      assert {"MIX_ENV", "test"} in env
      assert {"FOO", "bar"} in env
    end
  end

  describe "scrubbed_names/0" do
    test "matches the scrub entries exactly" do
      assert GitEnv.scrubbed_names() == Enum.map(GitEnv.scrubbed(), &elem(&1, 0))
    end
  end
end
