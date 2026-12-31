// SPDX-FileCopyrightText: 2000-2005 Pham Kim Long <unikey@gmail.com>
// SPDX-License-Identifier: GPL-2.0-or-later

//! Translates keys to typing events (`inputproc.cpp`).

use crate::tables::sym;

/// Typing method.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum Method {
    /// `w` alone and `[ ] { }` type ư and ơ.
    #[default]
    Telex,
    /// `w` only adds a hook or a breve, brackets are ordinary symbols.
    SimpleTelex,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum CharType {
    /// Letter that can be part of a Vietnamese word.
    Vietnamese,
    WordBreak,
    /// Anything else, including `f`, `j` and `w`.
    Other,
    /// Control characters and space: start over.
    Reset,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Action {
    /// Add a circumflex to this vowel.
    Roof(i16),
    /// Add a horn or a breve to whichever vowel takes it.
    Hook,
    Dd,
    Tone(i16),
    /// `w` in Telex: a hook, or ư if there is nothing to hook.
    TelexW,
    /// Type this symbol.
    Map(i16),
    Append,
}

#[derive(Clone, Copy, Debug)]
pub(crate) struct KeyEvent {
    pub action: Action,
    pub char_type: CharType,
    pub sym: i16,
    pub key: u8,
}

pub(crate) fn is_word_break(key: u8) -> bool {
    // Neither `~`, '`' nor `^`, as in the original.
    b" ,;:.\"'!?<>=+-*/\\_@#$%&(){}[]|".contains(&key)
}

/// Class of an ASCII character.
pub fn char_type(key: u8) -> CharType {
    match key {
        _ if is_word_break(key) => CharType::WordBreak,
        0..=32 => CharType::Reset,
        b'f' | b'F' | b'j' | b'J' | b'w' | b'W' => CharType::Other,
        b'a'..=b'z' | b'A'..=b'Z' => CharType::Vietnamese,
        _ => CharType::Other,
    }
}

/// Symbol of an ASCII letter, or `NIL`.
pub(crate) fn letter(key: u8) -> i16 {
    const LOWER: [i16; 26] = [
        sym::a,
        sym::b,
        sym::c,
        sym::d,
        sym::e,
        sym::f,
        sym::g,
        sym::h,
        sym::i,
        sym::j,
        sym::k,
        sym::l,
        sym::m,
        sym::n,
        sym::o,
        sym::p,
        sym::q,
        sym::r,
        sym::s,
        sym::t,
        sym::u,
        sym::v,
        sym::w,
        sym::x,
        sym::y,
        sym::z,
    ];
    match key {
        b'a'..=b'z' => LOWER[(key - b'a') as usize],
        b'A'..=b'Z' => LOWER[(key - b'A') as usize] - 1,
        _ => sym::NIL,
    }
}

impl Method {
    pub(crate) fn action(self, key: u8) -> Action {
        match (self, key.to_ascii_lowercase()) {
            (_, b'z') => Action::Tone(0),
            (_, b's') => Action::Tone(1),
            (_, b'f') => Action::Tone(2),
            (_, b'r') => Action::Tone(3),
            (_, b'x') => Action::Tone(4),
            (_, b'j') => Action::Tone(5),
            (_, b'a') => Action::Roof(sym::ar),
            (_, b'e') => Action::Roof(sym::er),
            (_, b'o') => Action::Roof(sym::or),
            (_, b'd') => Action::Dd,
            (Method::Telex, b'w') => Action::TelexW,
            (Method::SimpleTelex, b'w') => Action::Hook,
            (Method::Telex, b'[') => Action::Map(sym::oh),
            (Method::Telex, b']') => Action::Map(sym::uh),
            (Method::Telex, b'{') => Action::Map(sym::Oh),
            (Method::Telex, b'}') => Action::Map(sym::Uh),
            _ => Action::Append,
        }
    }

    pub(crate) fn event(self, key: u8) -> KeyEvent {
        let action = self.action(key);
        let (char_type, sym) = match action {
            Action::Map(sym) => (CharType::Vietnamese, sym),
            _ => (char_type(key), letter(key)),
        };
        KeyEvent {
            action,
            char_type,
            sym,
            key,
        }
    }
}
