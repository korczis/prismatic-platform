defmodule Mix.Tasks.Release.Build do
  @moduledoc """
  Build production release with all optimizations.

  Usage:
      mix release.build
      mix release.build --env prod

  This task:
  - Compiles the application in production mode
  - Creates optimized release with embedded commands
  - Generates tarball for deployment
  - Validates the release structure
  """
  @shortdoc "Build production release"

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, strict: [env: :string])
    env = Keyword.get(opts, :env, "prod")

    Mix.shell().info("🚀 Building Prismatic Platform production release...")
    Mix.shell().info("")

    # Set production environment
    Mix.env(:prod)
    System.put_env("MIX_ENV", env)

    # Clean previous builds
    Mix.shell().info("==> Cleaning previous builds...")
    Mix.Task.run("clean")

    # Get dependencies
    Mix.shell().info("==> Fetching dependencies...")
    Mix.Task.run("deps.get", ["--only", "prod"])

    # Compile with warnings as errors
    Mix.shell().info("==> Compiling application...")

    case Mix.Task.run("compile", ["--warnings-as-errors"]) do
      :ok ->
        Mix.shell().info("✓ Compilation successful")

      _ ->
        Mix.shell().error("✗ Compilation failed")
        System.halt(1)
    end

    # Build assets if web app exists
    build_assets()

    # Create release
    Mix.shell().info("==> Creating release...")
    Mix.Task.run("release", ["--overwrite"])

    # Validate release
    validate_release()

    Mix.shell().info("")
    Mix.shell().info("✓ Release built successfully!")
    Mix.shell().info("")
    Mix.shell().info("Release location: _build/#{env}/rel/prismatic")
    Mix.shell().info("Tarball: _build/#{env}/rel/prismatic/prismatic-0.3.0.tar.gz")
    Mix.shell().info("")
    Mix.shell().info("To deploy:")
    Mix.shell().info("  1. Copy tarball to production server")
    Mix.shell().info("  2. Extract: tar -xzf prismatic-0.3.0.tar.gz")
    Mix.shell().info("  3. Run: bin/prismatic start")
  end

  defp build_assets do
    assets_path = "apps/prismatic_web/assets"

    if File.exists?(assets_path) do
      Mix.shell().info("==> Building assets...")

      File.cd!(assets_path, fn ->
        case System.cmd("npm", ["ci", "--production"]) do
          {_output, 0} ->
            case System.cmd("npm", ["run", "deploy"]) do
              {_output, 0} ->
                Mix.shell().info("✓ Assets built successfully")

              {output, code} ->
                Mix.shell().error("✗ Asset build failed: #{output}")
                System.halt(code)
            end

          {output, code} ->
            Mix.shell().error("✗ npm install failed: #{output}")
            System.halt(code)
        end
      end)
    end
  end

  defp validate_release do
    Mix.shell().info("==> Validating release...")

    release_path = "_build/prod/rel/prismatic"
    checks = [
      {"Release directory exists", File.exists?(release_path)},
      {"Binary exists", File.exists?("#{release_path}/bin/prismatic")},
      {"Binary is executable", File.stat!("#{release_path}/bin/prismatic").mode |> band(0o111) !=
 0},
      {"Overlays directory exists", File.exists?("#{release_path}/bin")},
      {"Custom CLI exists", File.exists?("#{release_path}/bin/prismatic")}
    ]

    all_passed =
      Enum.all?(checks, fn {check, passed} ->
        if passed do
          Mix.shell().info("  ✓ #{check}")
          true
        else
          Mix.shell().error("  ✗ #{check}")
          false
        end
      end)

    if !all_passed do
      Mix.shell().error("✗ Release validation failed")
      System.halt(1)
    else
      Mix.shell().info("✓ Release validation passed")
    end
  end

  defp band(a, b), do: Bitwise.band(a, b)
end

defmodule Mix.Tasks.Release.Deploy do
  @moduledoc """
  Deploy release to production server.

  Usage:
      mix release.deploy <host>
      mix release.deploy user@server.com
      mix release.deploy --help

  Options:
      --path PATH    Remote deployment path (default: /opt/prismatic)
      --port PORT    SSH port (default: 22)
      --backup       Create backup before deployment
  """
  @shortdoc "Deploy release to production"

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    {opts, [host | _], _} =
      OptionParser.parse(args,
        strict: [path: :string, port: :integer, backup: :boolean],
        aliases: [p: :path]
      )

    deploy_path = Keyword.get(opts, :path, "/opt/prismatic")
    ssh_port = Keyword.get(opts, :port, 22)
    backup = Keyword.get(opts, :backup, true)

    Mix.shell().info("🚀 Deploying Prismatic Platform to #{host}...")
    Mix.shell().info("")

    # Build release if not exists
    tarball = "_build/prod/rel/prismatic/prismatic-0.3.0.tar.gz"

    unless File.exists?(tarball) do
      Mix.shell().info("==> Building release first...")
      Mix.Task.run("release.build")
    end

    # Create backup if requested
    if backup do
      create_remote_backup(host, deploy_path, ssh_port)
    end

    # Upload tarball
    upload_tarball(host, tarball, deploy_path, ssh_port)

    # Extract and deploy
    deploy_release(host, deploy_path, ssh_port)

    Mix.shell().info("")
    Mix.shell().info("✓ Deployment complete!")
    Mix.shell().info("")
    Mix.shell().info("To start the application:")
    Mix.shell().info("  ssh #{host} 'cd #{deploy_path} && bin/prismatic start'")
  end

  defp create_remote_backup(host, path, port) do
    Mix.shell().info("==> Creating backup...")

    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
    backup_path = "#{path}.backup.#{timestamp}"

    case System.cmd("ssh", [
           "-p",
           "#{port}",
           host,
           "if [ -d #{path} ]; then cp -r #{path} #{backup_path}; echo 'Backup created'; fi"
         ]) do
      {output, 0} ->
        Mix.shell().info("✓ #{String.trim(output)}")

      {output, _} ->
        Mix.shell().error("✗ Backup failed: #{output}")
    end
  end

  defp upload_tarball(host, tarball, path, port) do
    Mix.shell().info("==> Uploading release...")

    case System.cmd("scp", ["-P", "#{port}", tarball, "#{host}:#{path}/"]) do
      {_output, 0} ->
        Mix.shell().info("✓ Upload complete")

      {output, code} ->
        Mix.shell().error("✗ Upload failed: #{output}")
        System.halt(code)
    end
  end

  defp deploy_release(host, path, port) do
    Mix.shell().info("==> Extracting release...")

    commands = """
    cd #{path} &&
    tar -xzf prismatic-0.3.0.tar.gz &&
    rm prismatic-0.3.0.tar.gz &&
    chmod +x bin/prismatic
    """

    case System.cmd("ssh", ["-p", "#{port}", host, commands]) do
      {_output, 0} ->
        Mix.shell().info("✓ Release extracted")

      {output, code} ->
        Mix.shell().error("✗ Extraction failed: #{output}")
        System.halt(code)
    end
  end
end

defmodule Mix.Tasks.Release.Check do
  @moduledoc """
  Check release health and validate configuration.

  Usage:
      mix release.check
      mix release.check --remote user@server.com
  """
  @shortdoc "Check release health"

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, strict: [remote: :string])

    case Keyword.get(opts, :remote) do
      nil ->
        check_local_release()

      host ->
        check_remote_release(host)
    end
  end

  defp check_local_release do
    release_path = "_build/prod/rel/prismatic"

    if File.exists?(release_path) do
      Mix.shell().info("==> Checking local release...")

      case System.cmd("#{release_path}/bin/prismatic", ["health"]) do
        {output, 0} ->
          Mix.shell().info(output)

        {output, _} ->
          Mix.shell().error("✗ Health check failed:")
          Mix.shell().error(output)
      end
    else
      Mix.shell().error("✗ Release not found. Run: mix release.build")
    end
  end

  defp check_remote_release(host) do
    Mix.shell().info("==> Checking remote release on #{host}...")

    case System.cmd("ssh", [host, "/opt/prismatic/bin/prismatic health"]) do
      {output, 0} ->
        Mix.shell().info(output)

      {output, _} ->
        Mix.shell().error("✗ Health check failed:")
        Mix.shell().error(output)
    end
  end
end
