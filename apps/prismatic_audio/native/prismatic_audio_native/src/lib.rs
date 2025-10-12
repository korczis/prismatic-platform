// Phase 4: Minimal NIF stub
// Full audio processing NIFs will be implemented in Phase 5-6

#[rustler::nif]
fn add(a: i64, b: i64) -> i64 {
    a + b
}

rustler::init!("Elixir.PrismaticAudio.Native");