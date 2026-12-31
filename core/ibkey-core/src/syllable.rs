// SPDX-FileCopyrightText: 2000-2005 Pham Kim Long <unikey@gmail.com>
// SPDX-License-Identifier: GPL-2.0-or-later

//! Which letter sequences form a Vietnamese syllable.

use crate::tables::{cs, sym, vs, Consonants, Vowels, CONSONANTS, VC_PAIRS, VOWELS};

/// Panics if `v` is `NIL`.
pub(crate) fn vowels(v: i16) -> &'static Vowels {
    &VOWELS[v as usize]
}

pub(crate) fn consonants(c: i16) -> Option<&'static Consonants> {
    usize::try_from(c).ok().and_then(|c| CONSONANTS.get(c))
}

pub(crate) fn find_vowels(v: [i16; 3]) -> i16 {
    VOWELS
        .iter()
        .position(|e| e.v == v)
        .map_or(vs::NIL, |i| i as i16)
}

pub(crate) fn find_consonants(c: [i16; 3]) -> i16 {
    CONSONANTS
        .iter()
        .position(|e| e.c == c)
        .map_or(cs::NIL, |i| i as i16)
}

pub(crate) fn is_vowel(s: i16) -> bool {
    matches!(
        s,
        sym::A..=sym::ab5 | sym::E..=sym::er5 | sym::I..=sym::i5
            | sym::O..=sym::oh5 | sym::U..=sym::uh5 | sym::Y..=sym::y5
    )
}

pub(crate) fn is_valid_cv(c: i16, v: i16) -> bool {
    if c == cs::NIL || v == vs::NIL {
        return true;
    }
    let first = vowels(v).v[0];
    match c {
        cs::gi => first != sym::i,
        cs::qu => first != sym::u && first != sym::uh,
        cs::q => false,
        cs::k => matches!(
            v,
            vs::e
                | vs::i
                | vs::y
                | vs::er
                | vs::eo
                | vs::eu
                | vs::eru
                | vs::ia
                | vs::ie
                | vs::ier
                | vs::ieu
                | vs::ieru
        ),
        _ => true,
    }
}

fn is_valid_vc(v: i16, c: i16) -> bool {
    if v == vs::NIL || c == cs::NIL {
        return true;
    }
    vowels(v).con_suffix
        && consonants(c).is_some_and(|c| c.suffix)
        && VC_PAIRS.binary_search(&(v, c)).is_ok()
}

/// Whether an initial consonant, vowels and a final consonant go together.
/// Each is an index into the tables, or -1 if absent.
pub fn is_valid_cvc(c1: i16, v: i16, c2: i16) -> bool {
    if v == vs::NIL {
        return c1 == cs::NIL || c2 != cs::NIL;
    }
    if c1 == cs::NIL {
        return is_valid_vc(v, c2);
    }
    if c2 == cs::NIL {
        return is_valid_cv(c1, v);
    }
    if is_valid_vc(v, c2) {
        return is_valid_cv(c1, v);
    }
    // quyn, quynh, gieng, giêng
    (c1 == cs::qu && v == vs::y && matches!(c2, cs::n | cs::nh))
        || (c1 == cs::gi && matches!(v, vs::e | vs::er) && matches!(c2, cs::n | cs::ng))
}
