ExUnit.start()

# Configure application for testing
Application.put_env(:prismatic_prisc, :env, :test)
Application.put_env(:prismatic_prisc, :enabled, false)

# Configure Vault for testing with a test key
test_key = :crypto.strong_rand_bytes(32) |> Base.encode64()

Application.put_env(:prismatic_prisc, PrismaticPrisc.Vault,
  ciphers: [
    default: {
      Cloak.Ciphers.AES.GCM,
      tag: "AES.GCM.V1.TEST",
      key: Base.decode64!(test_key)
    }
  ]
)
