//! Vietnamese Telex typing engine.
//!
//! A port of UniKey's `ukengine` by Pham Kim Long, limited to Telex and
//! Simple Telex with Unicode output. The behaviour is checked key by key
//! against the C++ original; `tests/behaviour.rs` pins the result.
//!
//! [`Session`] is what an input method front end wants. [`Engine`] is the
//! underlying state machine, which only reports edits.

#![forbid(unsafe_code)]

mod engine;
mod input;
mod session;
mod syllable;
#[rustfmt::skip]
#[allow(non_upper_case_globals)]
mod tables;

pub use engine::{Config, Edit, Engine};
pub use input::{char_type, CharType, Method};
pub use session::{Response, Session};
pub use syllable::is_valid_cvc;
pub use tables::{CONSONANTS, VOWELS};
