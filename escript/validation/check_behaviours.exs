# Simple script to check behaviour attributes without starting the application
Code.compiler_options(ignore_module_conflict: true)

# Load only the modules we need without starting the app
Code.require_file("apps/prismatic_storage_core/lib/prismatic_storage_core.ex")
Code.require_file("apps/prismatic_storage_core/lib/prismatic_storage_core/traits/identifiable.ex")
Code.require_file("apps/prismatic_storage_core/lib/prismatic_storage_core/traits/storable.ex")
Code.require_file("apps/prismatic_storage_core/lib/prismatic_storage_core/traits/queryable.ex")
Code.require_file("apps/prismatic_storage_core/lib/prismatic_storage_core/traits/streamable.ex")
Code.require_file("apps/prismatic_storage_core/lib/prismatic_storage_core/traits/transactional.ex")
Code.require_file("apps/prismatic_storage_core/lib/prismatic_storage_core/adapter.ex")

# Now load the Ecto adapter
Code.require_file("apps/prismatic_storage_ecto/lib/prismatic_storage_ecto.ex")

# Check the behaviour attributes
behaviours = PrismaticStorageEcto.module_info(:attributes) |> Keyword.get(:behaviour, [])

IO.puts("Behaviours registered for PrismaticStorageEcto:")
IO.inspect(behaviours, pretty: true)

IO.puts("\nExpected behaviours:")
expected = [
  PrismaticStorageCore.Traits.Storable,
  PrismaticStorageCore.Traits.Identifiable,
  PrismaticStorageCore.Traits.Queryable,
  PrismaticStorageCore.Traits.Streamable,
  PrismaticStorageCore.Traits.Transactional
]
IO.inspect(expected, pretty: true)

IO.puts("\nMissing behaviours:")
missing = expected -- behaviours
IO.inspect(missing, pretty: true)
