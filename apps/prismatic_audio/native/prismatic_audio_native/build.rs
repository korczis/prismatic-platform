//! Build script for prismatic_audio_native
//!
//! Handles linking to whisper.cpp static libraries.
//! Supports macOS (Metal GPU) and Linux (CPU/CUDA).

use std::env;
use std::path::Path;

fn main() {
    // Get whisper.cpp path from environment or use default
    let whisper_dir = env::var("WHISPER_CPP_PATH").unwrap_or_else(|_| {
        // Check common locations
        let home = env::var("HOME").unwrap_or_else(|_| ".".to_string());
        let candidates = vec![
            format!("{}/whisper.cpp", home),
            format!("{}/dev/whisper.cpp", home),
            "/usr/local/whisper.cpp".to_string(),
            "/opt/whisper.cpp".to_string(),
        ];

        for candidate in &candidates {
            if Path::new(candidate).exists() {
                return candidate.clone();
            }
        }

        // Default - will fail linkage if not found
        format!("{}/whisper.cpp", home)
    });

    let whisper_build = format!("{}/build", whisper_dir);

    // Check if whisper.cpp is built
    let whisper_lib = Path::new(&whisper_build).join("libwhisper.a");
    if !whisper_lib.exists() {
        // Print helpful error message
        println!("cargo:warning=whisper.cpp not found or not built at: {}", whisper_dir);
        println!("cargo:warning=To enable local Whisper STT:");
        println!("cargo:warning=  1. Clone: git clone https://github.com/ggerganov/whisper.cpp.git ~/whisper.cpp");
        println!("cargo:warning=  2. Build: cd ~/whisper.cpp && mkdir build && cd build && cmake .. && make -j");
        println!("cargo:warning=  3. Set: export WHISPER_CPP_PATH=~/whisper.cpp");
        println!("cargo:warning=Building without whisper.cpp support (stub mode)");

        // Create stub implementation flag
        println!("cargo:rustc-cfg=whisper_stub");
        return;
    }

    println!("cargo:rustc-cfg=whisper_enabled");
    println!("cargo:rerun-if-env-changed=WHISPER_CPP_PATH");
    println!("cargo:rerun-if-changed={}", whisper_dir);

    // Link whisper static library
    println!("cargo:rustc-link-search=native={}", whisper_build);
    println!("cargo:rustc-link-search=native={}/src", whisper_build);
    println!("cargo:rustc-link-lib=static=whisper");

    // GGML libraries (whisper.cpp dependencies)
    let ggml_path = format!("{}/ggml/src", whisper_build);
    if Path::new(&ggml_path).exists() {
        println!("cargo:rustc-link-search=native={}", ggml_path);
        println!("cargo:rustc-link-lib=static=ggml");
        println!("cargo:rustc-link-lib=static=ggml-base");
        println!("cargo:rustc-link-lib=static=ggml-cpu");
    }

    // Platform-specific linking
    let target_os = env::var("CARGO_CFG_TARGET_OS").unwrap_or_default();
    let target_arch = env::var("CARGO_CFG_TARGET_ARCH").unwrap_or_default();

    match target_os.as_str() {
        "macos" => {
            // macOS frameworks
            println!("cargo:rustc-link-lib=framework=Foundation");
            println!("cargo:rustc-link-lib=framework=Accelerate");
            println!("cargo:rustc-link-lib=c++");

            // Apple Silicon Metal support
            if target_arch == "aarch64" {
                let metal_path = format!("{}/ggml/src/ggml-metal", whisper_build);
                if Path::new(&metal_path).exists() {
                    println!("cargo:rustc-link-search=native={}", metal_path);
                    println!("cargo:rustc-link-lib=static=ggml-metal");
                }

                println!("cargo:rustc-link-lib=framework=Metal");
                println!("cargo:rustc-link-lib=framework=MetalKit");

                // CoreML support (optional)
                let coreml_lib = format!("{}/libwhisper.coreml.a", whisper_build);
                if Path::new(&coreml_lib).exists() {
                    println!("cargo:rustc-link-lib=static=whisper.coreml");
                    println!("cargo:rustc-link-lib=framework=CoreML");
                }
            }
        }
        "linux" => {
            // Linux standard libraries
            println!("cargo:rustc-link-lib=stdc++");
            println!("cargo:rustc-link-lib=pthread");
            println!("cargo:rustc-link-lib=m");

            // BLAS support (optional)
            let blas_path = format!("{}/ggml/src/ggml-blas", whisper_build);
            if Path::new(&blas_path).exists() {
                println!("cargo:rustc-link-search=native={}", blas_path);
                println!("cargo:rustc-link-lib=static=ggml-blas");
                println!("cargo:rustc-link-lib=openblas");
            }

            // CUDA support (optional)
            let cuda_path = format!("{}/ggml/src/ggml-cuda", whisper_build);
            if Path::new(&cuda_path).exists() {
                println!("cargo:rustc-link-search=native={}", cuda_path);
                println!("cargo:rustc-link-lib=static=ggml-cuda");
                println!("cargo:rustc-link-lib=cuda");
                println!("cargo:rustc-link-lib=cudart");
                println!("cargo:rustc-link-lib=cublas");
            }
        }
        "windows" => {
            println!("cargo:rustc-link-lib=user32");
            // Windows builds typically use MSVC runtime
        }
        _ => {
            println!("cargo:warning=Unknown target OS: {}", target_os);
        }
    }
}
