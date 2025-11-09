# Load support files
Code.require_file("support/property_generators.ex", __DIR__)

# Exclude doctest for trait modules with example MyAdapter that isn't defined
ExUnit.start(exclude: [:doctest])
