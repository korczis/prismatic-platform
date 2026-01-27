//! Prismatic Audio Native - Rust NIF for high-performance audio processing
//!
//! Phase 8: Local Whisper STT implementation with resource pooling,
//! audio preprocessing, and Metal GPU acceleration on Apple Silicon.
//!
//! ## Compilation Modes
//!
//! - **whisper_enabled**: Full whisper.cpp integration (requires WHISPER_CPP_PATH)
//! - **whisper_stub**: Graceful degradation mode (returns informative errors)

use rustler::{Env, ResourceArc, Term};
use std::sync::Mutex;

// ============================================================================
// Conditional FFI bindings (only when whisper.cpp is available)
// ============================================================================

#[cfg(whisper_enabled)]
mod whisper_ffi {
    use std::ffi::{c_char, c_float, c_int, c_void};

    #[allow(non_camel_case_types)]
    pub type whisper_context = c_void;

    /// Whisper sampling strategy
    pub const WHISPER_SAMPLING_GREEDY: c_int = 0;
    #[allow(dead_code)]
    pub const WHISPER_SAMPLING_BEAM_SEARCH: c_int = 1;

    /// Whisper full params structure (simplified - matches whisper.cpp layout)
    #[repr(C)]
    #[derive(Debug, Copy, Clone)]
    #[allow(non_camel_case_types)]
    pub struct whisper_full_params {
        pub strategy: c_int,
        pub n_threads: c_int,
        pub n_max_text_ctx: c_int,
        pub offset_ms: c_int,
        pub duration_ms: c_int,
        pub translate: bool,
        pub no_context: bool,
        pub single_segment: bool,
        pub print_special: bool,
        pub print_progress: bool,
        pub print_realtime: bool,
        pub print_timestamps: bool,
        pub token_timestamps: bool,
        pub tdrz_enable: bool,
        pub initial_prompt: *const c_char,
        pub prompt_tokens: *const c_int,
        pub prompt_n_tokens: c_int,
        pub language: *const c_char,
        pub detect_language: bool,
        pub suppress_blank: bool,
        pub suppress_non_speech_tokens: bool,
        pub temperature: c_float,
        pub max_initial_ts: c_float,
        pub length_penalty: c_float,
        pub temperature_inc: c_float,
        pub entropy_thold: c_float,
        pub logprob_thold: c_float,
        pub no_speech_thold: c_float,
        // Greedy params
        pub greedy_best_of: c_int,
        // Beam search params
        pub beam_search_beam_size: c_int,
        pub beam_search_patience: c_float,
    }

    /// Context params for GPU/CPU configuration
    #[repr(C)]
    #[derive(Debug, Copy, Clone)]
    #[allow(non_camel_case_types)]
    pub struct whisper_context_params {
        pub use_gpu: bool,
        pub gpu_device: c_int,
    }

    impl Default for whisper_context_params {
        fn default() -> Self {
            Self {
                use_gpu: true,
                gpu_device: 0,
            }
        }
    }

    extern "C" {
        pub fn whisper_init_from_file(path: *const c_char) -> *mut whisper_context;
        pub fn whisper_init_from_file_with_params(
            path: *const c_char,
            params: whisper_context_params,
        ) -> *mut whisper_context;
        pub fn whisper_full_default_params(strategy: c_int) -> whisper_full_params;
        pub fn whisper_full(
            ctx: *mut whisper_context,
            params: whisper_full_params,
            pcmf32: *const c_float,
            n_samples: c_int,
        ) -> c_int;
        pub fn whisper_full_n_segments(ctx: *mut whisper_context) -> c_int;
        pub fn whisper_full_get_segment_text(ctx: *mut whisper_context, i: c_int) -> *const c_char;
        pub fn whisper_full_get_segment_t0(ctx: *mut whisper_context, i: c_int) -> i64;
        pub fn whisper_full_get_segment_t1(ctx: *mut whisper_context, i: c_int) -> i64;
        pub fn whisper_free(ctx: *mut whisper_context);
        pub fn whisper_print_system_info() -> *const c_char;
    }
}

// ============================================================================
// Resource Management
// ============================================================================

/// Thread-safe wrapper for whisper context with resource pooling
struct WhisperModel {
    #[cfg(whisper_enabled)]
    ctx: Mutex<Option<*mut whisper_ffi::whisper_context>>,
    #[cfg(whisper_stub)]
    _ctx: Mutex<Option<()>>,
    model_path: String,
    #[allow(dead_code)]
    loaded_at: std::time::Instant,
}

impl WhisperModel {
    #[cfg(whisper_enabled)]
    fn new(ctx: *mut whisper_ffi::whisper_context, model_path: String) -> Self {
        Self {
            ctx: Mutex::new(Some(ctx)),
            model_path,
            loaded_at: std::time::Instant::now(),
        }
    }

    #[cfg(whisper_stub)]
    fn new_stub(model_path: String) -> Self {
        Self {
            _ctx: Mutex::new(None),
            model_path,
            loaded_at: std::time::Instant::now(),
        }
    }
}

impl Drop for WhisperModel {
    fn drop(&mut self) {
        #[cfg(whisper_enabled)]
        {
            if let Ok(mut guard) = self.ctx.lock() {
                if let Some(ctx) = guard.take() {
                    unsafe {
                        whisper_ffi::whisper_free(ctx);
                    }
                }
            }
        }
    }
}

// Safety: whisper_context is thread-safe when accessed through mutex
unsafe impl Send for WhisperModel {}
unsafe impl Sync for WhisperModel {}

/// Transcription result with segments
#[derive(Debug, Clone)]
struct TranscriptionSegment {
    text: String,
    start_ms: i64,
    end_ms: i64,
}

#[derive(Debug, Clone)]
struct TranscriptionResult {
    text: String,
    segments: Vec<TranscriptionSegment>,
    language: String,
    processing_time_ms: u64,
}

// Rustler encoder for TranscriptionResult
impl rustler::Encoder for TranscriptionResult {
    fn encode<'a>(&self, env: Env<'a>) -> Term<'a> {
        let segments: Vec<_> = self
            .segments
            .iter()
            .map(|s| {
                (
                    ("text", s.text.as_str()),
                    ("start_ms", s.start_ms),
                    ("end_ms", s.end_ms),
                )
            })
            .collect();

        (
            ("text", self.text.as_str()),
            ("segments", segments),
            ("language", self.language.as_str()),
            ("processing_time_ms", self.processing_time_ms),
        )
            .encode(env)
    }
}

// ============================================================================
// NIF Functions - Whisper Enabled Mode
// ============================================================================

#[cfg(whisper_enabled)]
mod whisper_nifs {
    use super::*;
    use std::ffi::{c_int, CStr, CString};

    /// Load whisper model from file path
    #[rustler::nif(schedule = "DirtyCpu")]
    pub fn load_model(model_path: String, use_gpu: bool) -> Result<ResourceArc<WhisperModel>, String> {
        let c_path = CString::new(model_path.clone())
            .map_err(|_| "Invalid model path: contains null bytes".to_string())?;

        let ctx = unsafe {
            let params = whisper_ffi::whisper_context_params {
                use_gpu,
                gpu_device: 0,
            };
            let ctx = whisper_ffi::whisper_init_from_file_with_params(c_path.as_ptr(), params);
            if ctx.is_null() {
                return Err(format!(
                    "Failed to load whisper model from '{}'. Ensure the model file exists and is valid.",
                    model_path
                ));
            }
            ctx
        };

        Ok(ResourceArc::new(WhisperModel::new(ctx, model_path)))
    }

    /// Transcribe audio using a preloaded model
    #[rustler::nif(schedule = "DirtyCpu")]
    pub fn transcribe_with_model(
        model: ResourceArc<WhisperModel>,
        audio_data: Vec<f32>,
        language: String,
        n_threads: i32,
    ) -> Result<TranscriptionResult, String> {
        let start_time = std::time::Instant::now();

        if audio_data.is_empty() {
            return Err("Audio data is empty".to_string());
        }

        let ctx_guard = model
            .ctx
            .lock()
            .map_err(|_| "Failed to acquire model lock".to_string())?;

        let ctx = ctx_guard
            .ok_or("Model context is not initialized")?;

        let c_language = CString::new(language.clone())
            .map_err(|_| "Invalid language code".to_string())?;

        let mut params = unsafe { whisper_ffi::whisper_full_default_params(whisper_ffi::WHISPER_SAMPLING_GREEDY) };
        params.n_threads = n_threads.max(1).min(16);
        params.print_progress = false;
        params.print_realtime = false;
        params.print_timestamps = false;
        params.language = c_language.as_ptr();
        params.translate = false;

        let result = unsafe {
            whisper_ffi::whisper_full(ctx, params, audio_data.as_ptr(), audio_data.len() as c_int)
        };

        if result != 0 {
            return Err(format!(
                "Whisper transcription failed with error code: {}",
                result
            ));
        }

        let mut segments = Vec::new();
        let mut full_text = String::new();

        unsafe {
            let n_segments = whisper_ffi::whisper_full_n_segments(ctx);
            for i in 0..n_segments {
                let text_ptr = whisper_ffi::whisper_full_get_segment_text(ctx, i);
                if !text_ptr.is_null() {
                    let text = CStr::from_ptr(text_ptr)
                        .to_string_lossy()
                        .trim()
                        .to_string();

                    if !text.is_empty() {
                        let t0 = whisper_ffi::whisper_full_get_segment_t0(ctx, i);
                        let t1 = whisper_ffi::whisper_full_get_segment_t1(ctx, i);

                        segments.push(TranscriptionSegment {
                            text: text.clone(),
                            start_ms: t0 * 10,
                            end_ms: t1 * 10,
                        });

                        if !full_text.is_empty() {
                            full_text.push(' ');
                        }
                        full_text.push_str(&text);
                    }
                }
            }
        }

        let processing_time_ms = start_time.elapsed().as_millis() as u64;

        Ok(TranscriptionResult {
            text: full_text,
            segments,
            language,
            processing_time_ms,
        })
    }

    /// Single-call transcription
    #[rustler::nif(schedule = "DirtyCpu")]
    pub fn transcribe(
        model_path: String,
        audio_data: Vec<f32>,
        language: String,
        n_threads: i32,
        use_gpu: bool,
    ) -> Result<TranscriptionResult, String> {
        let start_time = std::time::Instant::now();

        if audio_data.is_empty() {
            return Err("Audio data is empty".to_string());
        }

        let c_path = CString::new(model_path.clone())
            .map_err(|_| "Invalid model path".to_string())?;

        let c_language = CString::new(language.clone())
            .map_err(|_| "Invalid language code".to_string())?;

        let ctx = unsafe {
            let params = whisper_ffi::whisper_context_params {
                use_gpu,
                gpu_device: 0,
            };
            let ctx = whisper_ffi::whisper_init_from_file_with_params(c_path.as_ptr(), params);
            if ctx.is_null() {
                return Err(format!("Failed to load model from '{}'", model_path));
            }
            ctx
        };

        let mut params = unsafe { whisper_ffi::whisper_full_default_params(whisper_ffi::WHISPER_SAMPLING_GREEDY) };
        params.n_threads = n_threads.max(1).min(16);
        params.print_progress = false;
        params.print_realtime = false;
        params.print_timestamps = false;
        params.language = c_language.as_ptr();
        params.translate = false;

        let result = unsafe {
            whisper_ffi::whisper_full(ctx, params, audio_data.as_ptr(), audio_data.len() as c_int)
        };

        if result != 0 {
            unsafe { whisper_ffi::whisper_free(ctx) };
            return Err(format!("Transcription failed with code: {}", result));
        }

        let mut segments = Vec::new();
        let mut full_text = String::new();

        unsafe {
            let n_segments = whisper_ffi::whisper_full_n_segments(ctx);
            for i in 0..n_segments {
                let text_ptr = whisper_ffi::whisper_full_get_segment_text(ctx, i);
                if !text_ptr.is_null() {
                    let text = CStr::from_ptr(text_ptr)
                        .to_string_lossy()
                        .trim()
                        .to_string();

                    if !text.is_empty() {
                        let t0 = whisper_ffi::whisper_full_get_segment_t0(ctx, i);
                        let t1 = whisper_ffi::whisper_full_get_segment_t1(ctx, i);

                        segments.push(TranscriptionSegment {
                            text: text.clone(),
                            start_ms: t0 * 10,
                            end_ms: t1 * 10,
                        });

                        if !full_text.is_empty() {
                            full_text.push(' ');
                        }
                        full_text.push_str(&text);
                    }
                }
            }
        }

        unsafe { whisper_ffi::whisper_free(ctx) };

        let processing_time_ms = start_time.elapsed().as_millis() as u64;

        Ok(TranscriptionResult {
            text: full_text,
            segments,
            language,
            processing_time_ms,
        })
    }

    /// Get whisper.cpp system information
    #[rustler::nif]
    pub fn system_info() -> String {
        unsafe {
            let info = whisper_ffi::whisper_print_system_info();
            if info.is_null() {
                "Unknown".to_string()
            } else {
                CStr::from_ptr(info).to_string_lossy().to_string()
            }
        }
    }

    /// Check if whisper.cpp is available
    #[rustler::nif]
    pub fn whisper_available() -> bool {
        true
    }
}

// ============================================================================
// NIF Functions - Stub Mode (whisper.cpp not available)
// ============================================================================

#[cfg(whisper_stub)]
mod whisper_nifs {
    use super::*;

    const STUB_ERROR: &str = "whisper.cpp not installed. To enable local Whisper STT:\n\
        1. Clone: git clone https://github.com/ggerganov/whisper.cpp.git ~/whisper.cpp\n\
        2. Build: cd ~/whisper.cpp && mkdir build && cd build && cmake .. -DWHISPER_METAL=ON && make -j\n\
        3. Download model: cd ~/whisper.cpp/models && ./download-ggml-model.sh base.en\n\
        4. Set: export WHISPER_CPP_PATH=~/whisper.cpp\n\
        5. Recompile: mix deps.compile prismatic_audio --force";

    /// Load whisper model - stub returns informative error
    #[rustler::nif(schedule = "DirtyCpu")]
    pub fn load_model(_model_path: String, _use_gpu: bool) -> Result<ResourceArc<WhisperModel>, String> {
        Err(STUB_ERROR.to_string())
    }

    /// Transcribe with model - stub returns informative error
    #[rustler::nif(schedule = "DirtyCpu")]
    pub fn transcribe_with_model(
        _model: ResourceArc<WhisperModel>,
        _audio_data: Vec<f32>,
        _language: String,
        _n_threads: i32,
    ) -> Result<TranscriptionResult, String> {
        Err(STUB_ERROR.to_string())
    }

    /// Single-call transcription - stub returns informative error
    #[rustler::nif(schedule = "DirtyCpu")]
    pub fn transcribe(
        _model_path: String,
        _audio_data: Vec<f32>,
        _language: String,
        _n_threads: i32,
        _use_gpu: bool,
    ) -> Result<TranscriptionResult, String> {
        Err(STUB_ERROR.to_string())
    }

    /// Get system information - stub mode
    #[rustler::nif]
    pub fn system_info() -> String {
        "whisper.cpp not installed (stub mode)".to_string()
    }

    /// Check if whisper.cpp is available - stub returns false
    #[rustler::nif]
    pub fn whisper_available() -> bool {
        false
    }
}

// ============================================================================
// Audio Processing Functions (Always Available)
// ============================================================================

/// Convert PCM16 audio to float32 (required by whisper.cpp)
#[rustler::nif]
fn pcm16_to_float32(pcm_data: Vec<i16>) -> Vec<f32> {
    pcm_data
        .iter()
        .map(|&sample| sample as f32 / 32768.0)
        .collect()
}

/// Simple audio normalization
#[rustler::nif]
fn normalize_audio(audio: Vec<f32>) -> Vec<f32> {
    if audio.is_empty() {
        return audio;
    }

    let max_amplitude = audio
        .iter()
        .map(|&x| x.abs())
        .fold(0.0f32, |a, b| a.max(b));

    if max_amplitude < 0.001 {
        // Silence or near-silence
        return audio;
    }

    let scale = 0.95 / max_amplitude;
    audio.iter().map(|&x| x * scale).collect()
}

/// Basic utility: add two numbers (kept for backwards compatibility and NIF testing)
#[rustler::nif]
fn add(a: i64, b: i64) -> i64 {
    a + b
}

// ============================================================================
// Module Initialization
// ============================================================================

fn load(env: Env, _: Term) -> bool {
    rustler::resource!(WhisperModel, env);
    true
}

rustler::init!(
    "Elixir.PrismaticAudio.Native",
    [
        add,
        whisper_nifs::load_model,
        whisper_nifs::transcribe_with_model,
        whisper_nifs::transcribe,
        whisper_nifs::system_info,
        whisper_nifs::whisper_available,
        pcm16_to_float32,
        normalize_audio,
    ],
    load = load
);
