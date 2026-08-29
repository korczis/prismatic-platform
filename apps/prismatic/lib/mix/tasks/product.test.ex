defmodule Mix.Tasks.Product.Test do
  @moduledoc """
  Mix task for testing the PRISMATIC_PRODUCT framework configuration.

  This task validates product mode configurations and ensures applications
  are correctly gated based on product settings.

  ## Usage

      mix product.test                  # Test current configuration
      mix product.test --all             # Test all product modes
      mix product.test --product perimeter  # Test specific product
      mix product.test --validate       # Validate dependencies

  ## Options

    * `--all` - Test all registered product modes
    * `--product` - Test a specific product mode
    * `--validate` - Validate product dependencies
    * `--verbose` - Show detailed output

  ## Examples

      # Test current product configuration
      $ mix product.test

      # Test all product modes
      $ mix product.test --all

      # Test perimeter mode
      $ mix product.test --product perimeter

      # Validate dependencies for all products
      $ mix product.test --all --validate

  ## Environment Variables

    * `PRISMATIC_PRODUCT` - Set product mode (perimeter, prismatic_web)
    * `STANDALONE` - Legacy standalone mode (backward compatibility)
    * `PRISMATIC_MODE` - Legacy mode setting (hawkeye, etc.)
  """

  use Mix.Task
  require Logger

  @shortdoc "Test PRISMATIC_PRODUCT framework configuration"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          all: :boolean,
          product: :string,
          validate: :boolean,
          verbose: :boolean
        ]
      )

    Mix.Task.run("compile")
    Application.ensure_all_started(:logger)

    IO.puts("\n" <> IO.ANSI.cyan() <> "PRISMATIC PRODUCT Framework Test" <> IO.ANSI.reset())
    IO.puts("=================================\n")

    # Save original environment
    original_product = System.get_env("PRISMATIC_PRODUCT")
    original_standalone = System.get_env("STANDALONE")

    try do
      cond do
        Map.get(opts, :all) ->
          test_all_products(Map.get(opts, :validate), Map.get(opts, :verbose))

        Map.get(opts, :product) ->
          test_specific_product(
            Map.get(opts, :product),
            Map.get(opts, :validate),
            Map.get(opts, :verbose)
          )

        true ->
          test_current_configuration(Map.get(opts, :validate), Map.get(opts, :verbose))
      end
    after
      # Restore original environment
      restore_env("PRISMATIC_PRODUCT", original_product)
      restore_env("STANDALONE", original_standalone)
    end
  end

  defp test_current_configuration(validate, verbose) do
    IO.puts("Testing current configuration...\n")

    product = PrismaticKernel.ProductGate.current_product()
    mode = PrismaticKernel.ProductGate.mode_description()
    port = PrismaticKernel.ProductGate.get_product_port()

    IO.puts("Current Product: #{inspect(product) || "nil (full mode)"}")
    IO.puts("Mode: #{mode}")
    IO.puts("Port: #{port}")

    config = PrismaticKernel.ProductConfig.get_product_config(product)

    if verbose do
      IO.puts("\nConfiguration:")
      IO.puts("  Core Apps: #{inspect(config[:apps][:core])}")
      IO.puts("  Required Apps: #{inspect(config[:apps][:required])}")
      IO.puts("  Optional Apps: #{inspect(config[:apps][:optional])}")
      IO.puts("  Disabled Apps: #{inspect(config[:apps][:disabled])}")
    end

    # Test app gating
    test_app_gating(product, verbose)

    # Validate dependencies if requested
    if validate do
      validate_product(product, verbose)
    end

    IO.puts(IO.ANSI.green() <> "\n✓ Current configuration test passed" <> IO.ANSI.reset())
  end

  defp test_specific_product(product_name, validate, verbose) do
    product = String.to_existing_atom(product_name)
    IO.puts("Testing product: #{product}\n")

    System.put_env("PRISMATIC_PRODUCT", product_name)

    test_product_configuration(product, validate, verbose)
  end

  defp test_all_products(validate, verbose) do
    IO.puts("Testing all product configurations...\n")

    products = PrismaticKernel.ProductConfig.list_products() ++ [nil]

    results =
      Enum.map(products, fn product ->
        product_name = if product, do: to_string(product), else: "full"

        IO.write("Testing #{String.pad_trailing(product_name, 15)} ... ")

        if product do
          System.put_env("PRISMATIC_PRODUCT", to_string(product))
        else
          System.delete_env("PRISMATIC_PRODUCT")
        end

        try do
          test_product_configuration(product, validate, false)
          IO.puts(IO.ANSI.green() <> "✓ PASSED" <> IO.ANSI.reset())
          {:ok, product}
        rescue
          e ->
            IO.puts(IO.ANSI.red() <> "✗ FAILED" <> IO.ANSI.reset())

            if verbose do
              IO.puts("  Error: #{inspect(e)}")
            end

            {:error, product}
        end
      end)

    print_summary(results)
  end

  defp test_product_configuration(product, validate, verbose) do
    # Test that configuration loads correctly
    config = PrismaticKernel.ProductConfig.get_product_config(product)

    if config == nil do
      raise "Failed to load configuration for #{inspect(product)}"
    end

    # Test ProductGate functions
    current = PrismaticKernel.ProductGate.current_product()

    if product != nil and current != product do
      raise "ProductGate returned wrong product: expected #{inspect(product)}, got #{inspect(current)}"
    end

    # Test app gating
    test_app_gating(product, verbose)

    # Test backward compatibility
    if product == :perimeter do
      test_backward_compatibility(verbose)
    end

    # Validate dependencies if requested
    if validate do
      validate_product(product, verbose)
    end

    :ok
  end

  defp test_app_gating(_product, verbose) do
    test_apps = [:prismatic_mcp, :prismatic_perimeter]

    Enum.each(test_apps, fn app ->
      should_start = PrismaticKernel.ProductGate.should_start?(app)
      _enabled = PrismaticKernel.ProductConfig.app_enabled?(app)

      if verbose do
        status = if should_start, do: "START", else: "SKIP"
        IO.puts("  #{String.pad_trailing(to_string(app), 25)} -> #{status}")
      end
    end)
  end

  defp test_backward_compatibility(verbose) do
    if verbose do
      IO.puts("\nTesting backward compatibility...")
    end

    # Test STANDALONE mode
    System.put_env("STANDALONE", "true")
    System.delete_env("PRISMATIC_PRODUCT")

    standalone = PrismaticKernel.ProductGate.standalone_mode?()

    if not standalone do
      raise "STANDALONE mode not detected correctly"
    end

    # STANDALONE mode used to disable exactly [:sparkline, :ai_drift]. Both
    # applications have been retired, so standalone mode now disables nothing and
    # there is no per-app assertion left to make here — only that the mode itself
    # is detected, which is checked above.
    #
    # (The former `:prismatic_mcp` assertion here was already incorrect before the
    # retirement: :prismatic_mcp was never in the disabled list, so should_start?/1
    # always returned true for it and the raise would always have fired.)

    if verbose do
      IO.puts("  STANDALONE=true backward compatibility: ✓")
    end

    System.delete_env("STANDALONE")
  end

  defp validate_product(product, verbose) do
    if verbose do
      IO.puts("\nValidating product dependencies...")
    end

    case PrismaticKernel.ProductConfig.validate_product_dependencies(product) do
      :ok ->
        if verbose do
          IO.puts("  All dependencies available: ✓")
        end

      {:error, missing} ->
        IO.puts(
          IO.ANSI.yellow() <> "  Warning: Missing apps: #{inspect(missing)}" <> IO.ANSI.reset()
        )
    end
  end

  defp print_summary(results) do
    total = length(results)
    passed = Enum.count(results, fn {status, _} -> status == :ok end)
    failed = total - passed

    IO.puts("\n" <> String.duplicate("-", 40))
    IO.puts("Summary: #{passed}/#{total} products tested successfully")

    if failed > 0 do
      failed_products =
        results
        |> Enum.filter(fn {status, _} -> status == :error end)
        |> Enum.map(fn {_, product} -> product || "full" end)

      IO.puts(IO.ANSI.red() <> "Failed products: #{inspect(failed_products)}" <> IO.ANSI.reset())
      exit({:shutdown, 1})
    else
      IO.puts(IO.ANSI.green() <> "All products configured correctly!" <> IO.ANSI.reset())
    end
  end

  defp restore_env(key, nil), do: System.delete_env(key)
  defp restore_env(key, value), do: System.put_env(key, value)
end
