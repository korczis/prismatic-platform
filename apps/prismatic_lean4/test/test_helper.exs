ExUnit.start()

# Test helpers for PrismaticLean4
defmodule PrismaticLean4.TestHelpers do
  @moduledoc """
  Test helpers for PrismaticLean4 testing.
  """

  @doc """
  Creates a temporary Lean4 theorem file for testing.
  """
  def create_test_theorem(content \\ default_theorem_content()) do
    tmp_dir = System.tmp_dir()
    file_path = Path.join(tmp_dir, "test_theorem_#{:rand.uniform(10000)}.lean")
    File.write!(file_path, content)
    file_path
  end

  @doc """
  Default theorem content for testing.
  """
  def default_theorem_content do
    """
    -- Test theorem for PrismaticLean4
    theorem test_theorem : ∀ (P : Prop), P → P :=
      fun P => fun h : P => h

    -- Trinity Bridge verification marker
    theorem trinity_bridge_test : True :=
      trivial
    """
  end

  @doc """
  Cleans up temporary test files.
  """
  def cleanup_test_files(file_paths) when is_list(file_paths) do
    Enum.each(file_paths, &File.rm/1)
  end

  def cleanup_test_files(file_path) when is_binary(file_path) do
    File.rm(file_path)
  end
end
