//! Pins the exact behaviour of the engine. The hashes were computed with the
//! original C++ engine of UniKey, which this one matched key by key.
//!
//! If a change is intended, check it with examples in `typing.rs` and then
//! update the hashes.

use ibkey_core::{Config, Engine, Method};

struct Subject(Engine);

impl Subject {
    fn new() -> Self {
        Subject(Engine::default())
    }
    fn configure(&mut self, config: Config) {
        self.0.set_config(config);
    }
    fn reset(&mut self) {
        self.0.reset();
    }
    fn key(&mut self, key: u8, caps_lock: bool) -> (usize, String) {
        let edit = self.0.key(key, caps_lock);
        (edit.backspaces, edit.text)
    }
    fn backspace(&mut self) -> (usize, String) {
        let edit = self.0.backspace();
        (edit.backspaces, edit.text)
    }
}

/// FNV-1a
struct Hash(u64);

impl Hash {
    fn add(&mut self, (backspaces, text): (usize, String)) {
        for byte in [backspaces as u8]
            .into_iter()
            .chain(text.bytes())
            .chain([0xff])
        {
            self.0 = (self.0 ^ byte as u64).wrapping_mul(0x0100_0000_01b3);
        }
    }
}

struct Rng(u64);

impl Rng {
    fn below(&mut self, n: usize) -> usize {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        ((self.0.wrapping_mul(0x2545_F491_4F6C_DD1D) >> 32) % n as u64) as usize
    }
}

fn configs() -> impl Iterator<Item = Config> {
    (0..16).map(|bits| Config {
        method: if bits & 8 == 0 {
            Method::Telex
        } else {
            Method::SimpleTelex
        },
        modern_style: bits & 1 != 0,
        free_marking: bits & 2 == 0,
        check_syllable: bits & 4 == 0,
    })
}

/// Every lower case sequence of up to 4 letters, 3 for unusual settings.
fn all_short_sequences(subject: &mut Subject) -> u64 {
    let mut hash = Hash(0xcbf2_9ce4_8422_2325);
    for config in configs() {
        subject.configure(config);
        let usual = !config.modern_style && config.free_marking && config.check_syllable;
        for len in 1..=if usual { 4 } else { 3 } {
            for n in 0..26usize.pow(len) {
                subject.reset();
                for i in (0..len).rev() {
                    let letter = n / 26usize.pow(i) % 26;
                    hash.add(subject.key(b'a' + letter as u8, false));
                }
            }
        }
    }
    hash.0
}

/// Longer input with capitals, symbols, Backspace and full buffers.
fn random_sequences(subject: &mut Subject) -> u64 {
    let mut hash = Hash(0xcbf2_9ce4_8422_2325);
    let mut rng = Rng(0x9E37_79B9_7F4A_7C15);
    for config in configs() {
        subject.configure(config);
        for i in 0..6000 {
            subject.reset();
            let len = if i % 50 == 0 { 400 } else { 1 + rng.below(24) };
            for _ in 0..len {
                let letter = rng.below(26) as u8;
                hash.add(match rng.below(40) {
                    0..=2 => subject.backspace(),
                    3..=5 => subject.key(b' ', false),
                    6 => subject.key(1 + rng.below(127) as u8, false),
                    7..=8 => subject.key(b"[]{}"[rng.below(4)], false),
                    9..=11 => subject.key(b'A' + letter, false),
                    12 => subject.key(b'A' + letter, true),
                    13 => subject.key(b"[]{}"[rng.below(4)], true),
                    14..=26 => subject.key(b"aeiouyw"[rng.below(7)], false),
                    27..=32 => subject.key(b"sfrxjzdw"[rng.below(8)], false),
                    _ => subject.key(b'a' + letter, false),
                });
            }
            // Back over what is left in the buffer
            if i % 100 == 0 {
                (0..130).for_each(|_| hash.add(subject.backspace()));
            }
        }
    }
    hash.0
}

#[test]
fn behaviour_is_unchanged() {
    let mut subject = Subject::new();
    let hashes = [
        all_short_sequences(&mut subject),
        random_sequences(&mut subject),
    ];
    assert_eq!(
        hashes,
        [0x796a_465a_1ff4_ca09, 0x78aa_7fd6_a150_ce4d],
        "got {hashes:#x?}"
    );
}
