// SPDX-License-Identifier: GPL-2.0-or-later

//! C interface, documented in `include/ibkey.h`.

use ibkey_core::{Config, Method, Session};

#[allow(non_camel_case_types)]
pub struct ibk_session {
    session: Session,
    /// Keeps the text returned to the caller alive.
    commit: String,
}

#[repr(C)]
#[derive(Clone, Copy)]
#[allow(non_camel_case_types)]
pub struct ibk_config {
    pub method: u32,
    pub modern_style: bool,
    pub free_marking: bool,
    pub check_syllable: bool,
}

#[repr(C)]
#[allow(non_camel_case_types)]
pub struct ibk_text {
    pub data: *const u8,
    pub len: usize,
}

#[repr(C)]
#[allow(non_camel_case_types)]
pub struct ibk_response {
    pub consumed: bool,
    pub commit: ibk_text,
    pub preedit: ibk_text,
}

impl From<ibk_config> for Config {
    fn from(c: ibk_config) -> Self {
        Config {
            method: if c.method == 1 {
                Method::SimpleTelex
            } else {
                Method::Telex
            },
            modern_style: c.modern_style,
            free_marking: c.free_marking,
            check_syllable: c.check_syllable,
        }
    }
}

fn text(s: &str) -> ibk_text {
    ibk_text {
        data: s.as_ptr(),
        len: s.len(),
    }
}

impl ibk_session {
    fn respond(&mut self, consumed: bool, commit: String) -> ibk_response {
        self.commit = commit;
        ibk_response {
            consumed,
            commit: text(&self.commit),
            preedit: text(self.session.preedit()),
        }
    }
}

#[no_mangle]
pub extern "C" fn ibk_default_config() -> ibk_config {
    let c = Config::default();
    ibk_config {
        method: (c.method == Method::SimpleTelex) as u32,
        modern_style: c.modern_style,
        free_marking: c.free_marking,
        check_syllable: c.check_syllable,
    }
}

#[no_mangle]
pub extern "C" fn ibk_session_new(config: ibk_config) -> *mut ibk_session {
    let session = Session::new(config.into());
    Box::into_raw(Box::new(ibk_session {
        session,
        commit: String::new(),
    }))
}

/// # Safety
/// `session` is NULL or comes from `ibk_session_new` and is not used again.
#[no_mangle]
pub unsafe extern "C" fn ibk_session_free(session: *mut ibk_session) {
    if !session.is_null() {
        drop(unsafe { Box::from_raw(session) });
    }
}

/// # Safety
/// `session` is valid and not in use by another thread.
#[no_mangle]
pub unsafe extern "C" fn ibk_session_set_config(
    session: *mut ibk_session,
    config: ibk_config,
) -> ibk_response {
    let s = unsafe { &mut *session };
    let word = s.session.set_config(config.into());
    s.respond(true, word)
}

/// # Safety
/// `session` is valid and not in use by another thread.
#[no_mangle]
pub unsafe extern "C" fn ibk_session_key(
    session: *mut ibk_session,
    character: u32,
    caps_lock: bool,
) -> ibk_response {
    let s = unsafe { &mut *session };
    // An invalid code point ends the word like any foreign character.
    let c = char::from_u32(character).unwrap_or(char::REPLACEMENT_CHARACTER);
    let response = s.session.key(c, caps_lock);
    s.respond(response.consumed, response.commit)
}

/// # Safety
/// `session` is valid and not in use by another thread.
#[no_mangle]
pub unsafe extern "C" fn ibk_session_backspace(session: *mut ibk_session) -> ibk_response {
    let s = unsafe { &mut *session };
    let consumed = s.session.backspace();
    s.respond(consumed, String::new())
}

/// # Safety
/// `session` is valid and not in use by another thread.
#[no_mangle]
pub unsafe extern "C" fn ibk_session_finish(session: *mut ibk_session) -> ibk_response {
    let s = unsafe { &mut *session };
    let word = s.session.finish();
    s.respond(false, word)
}
