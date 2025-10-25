defmodule DebugTraitsTest do
  use ExUnit.Case

  test "debug trait detection" do
    module = PrismaticStorageEcto

    IO.puts("\n=== DEBUG TRAIT DETECTION ===")
    IO.puts("Module: #{inspect(module)}")

    behaviours = module.module_info(:attributes) |> Keyword.get(:behaviour, [])
    IO.puts("\nBehaviours from module_info:")
    IO.puts("  #{inspect(behaviours)}")

    trait = PrismaticStorageCore.Traits.Identifiable
    IO.puts("\nTrait we're looking for:")
    IO.puts("  #{inspect(trait)}")

    IO.puts("\nIs trait in behaviours list?")
    IO.puts("  #{inspect(trait in behaviours)}")

    IO.puts("\nChecking each behaviour individually:")

    for behaviour <- behaviours do
      IO.puts("  #{inspect(behaviour)} == #{inspect(trait)}: #{behaviour == trait}")
    end

    # Now test the actual verify_traits function
    IO.puts("\n=== TESTING verify_traits ===")
    adapter = %PrismaticStorageEcto{}
    result = PrismaticStorageCore.verify_traits(adapter, [trait])
    IO.puts("Result: #{inspect(result)}")
  end
end
