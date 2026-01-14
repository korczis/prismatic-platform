IO.puts("Checking Anthropic model configuration...")
config = Application.get_env(:sparkline, Sparkline.Vision, [])
model = config[:anthropic_model]

if model do
  IO.puts("Configured model: #{model}")

  if model == "claude-3-opus-20240229" do
    IO.puts("❌ ERROR: Still using outdated model!")
  else
    IO.puts("✅ SUCCESS: Updated to new model!")
  end
else
  IO.puts("Using default model from code")
end

# Also check the module attribute directly
alias Sparkline.Vision.Providers.Anthropic
IO.puts("\nHardcoded model in Anthropic provider module:")
IO.puts("#{inspect(Anthropic.__info__(:attributes)[:vision_model])}")
