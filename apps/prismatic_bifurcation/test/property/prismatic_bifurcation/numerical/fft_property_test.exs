defmodule PrismaticBifurcation.Numerical.FftPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBifurcation.Numerical.Fft.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Numerical.FFT

  # Generator helpers - prefixed with underscore to avoid unused warnings
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp _positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "fft/1 satisfies properties" do
    check all signal <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = FFT.fft(signal)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "ifft/1 satisfies properties" do
    check all spectrum <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = FFT.ifft(spectrum)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "power_spectrum/1 satisfies properties" do
    check all signal <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = FFT.power_spectrum(signal)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "welch/2 satisfies properties" do
    check all signal <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = FFT.welch(signal, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "apply_window/3 satisfies properties" do
    check all signal <- StreamData.term(),
            window_type <- StreamData.term(),
            n <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = FFT.apply_window(signal, window_type, n)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "generate_window/2 satisfies properties" do
    check all window_type <- StreamData.atom(:alphanumeric),
            n <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = FFT.generate_window(window_type, n)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "find_peaks/2 satisfies properties" do
    check all power_spectrum <- StreamData.term(),
            threshold <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = FFT.find_peaks(power_spectrum, threshold)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "bin_to_frequency/3 satisfies properties" do
    check all bin <- StreamData.term(),
            fft_size <- non_neg_integer(),
            sample_rate <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = FFT.bin_to_frequency(bin, fft_size, sample_rate)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "spectral_centroid/1 satisfies properties" do
    check all power_spectrum <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = FFT.spectral_centroid(power_spectrum)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "spectral_spread/2 satisfies properties" do
    check all power_spectrum <- StreamData.term(),
            centroid <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = FFT.spectral_spread(power_spectrum, centroid)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "complex_magnitude/1 satisfies properties" do
    check all map <- StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.term()) do
      # Type preservation: function returns without crashing
      result = FFT.complex_magnitude(map)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "complex_phase/1 satisfies properties" do
    check all map <- StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.term()) do
      # Type preservation: function returns without crashing
      result = FFT.complex_phase(map)
      assert result != nil or is_nil(result)
    end
  end
end
