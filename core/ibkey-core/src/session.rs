// SPDX-FileCopyrightText: 2012-2018 CSSlayer <wengxt@gmail.com>
// SPDX-License-Identifier: GPL-2.0-or-later

//! Keeps the word being typed as preedit (marked) text until it is complete.
//! Based on `UnikeyState` in `src/unikey-im.cpp` of fcitx5-unikey.

use crate::engine::{Config, Edit, Engine};
use crate::input::{is_word_break, Action};

/// What the front end has to do after a key.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Response {
    /// If false, let the application handle the key as usual, after
    /// inserting `commit`.
    pub consumed: bool,
    /// Text to insert for good. Replaces the preedit.
    pub commit: String,
}

/// One text field.
#[derive(Clone, Debug, Default)]
pub struct Session {
    engine: Engine,
    preedit: String,
}

impl Session {
    pub fn new(config: Config) -> Self {
        Session {
            engine: Engine::new(config),
            preedit: String::new(),
        }
    }

    pub fn config(&self) -> Config {
        self.engine.config()
    }

    /// Changes the settings. Returns the unfinished word, to be committed.
    pub fn set_config(&mut self, config: Config) -> String {
        let word = self.finish();
        self.engine.set_config(config);
        word
    }

    /// The word being typed, to be shown after every call.
    pub fn preedit(&self) -> &str {
        &self.preedit
    }

    /// Handles a key that types a character. Shortcuts, Return, Tab, arrow
    /// keys and the like must call [`Session::finish`] instead.
    pub fn key(&mut self, c: char, caps_lock: bool) -> Response {
        if !matches!(c, ' '..='~') {
            return Response {
                consumed: false,
                commit: self.finish(),
            };
        }
        let key = c as u8;
        let word_break = is_word_break(key);

        // Nothing to compose yet: leave digits, spaces and symbols to the
        // application. The engine still sees them, "5as" is not "5á".
        if self.preedit.is_empty() && !self.types_letter(key) {
            if word_break {
                self.engine.reset();
            } else {
                self.engine.key(key, caps_lock);
            }
            return Response::default();
        }

        let edit = self.engine.key(key, caps_lock);
        let typed_as_is = edit.text.is_empty();
        self.apply(&edit);
        if typed_as_is {
            self.preedit.push(c);
        }
        let commit = if word_break && self.preedit.ends_with(c) {
            self.finish()
        } else {
            String::new()
        };
        Response {
            consumed: true,
            commit,
        }
    }

    /// Handles Backspace. Returns whether it was consumed.
    pub fn backspace(&mut self) -> bool {
        let edit = self.engine.backspace();
        if self.preedit.is_empty() {
            return false;
        }
        if edit.backspaces == 0 {
            // The engine has forgotten this far back.
            self.preedit.pop();
        }
        self.apply(&edit);
        true
    }

    /// Ends the word, for instance when the focus or the cursor moves.
    /// Returns the text to commit.
    pub fn finish(&mut self) -> String {
        self.engine.reset();
        std::mem::take(&mut self.preedit)
    }

    fn types_letter(&self, key: u8) -> bool {
        key.is_ascii_alphabetic()
            || matches!(self.engine.config().method.action(key), Action::Map(_))
    }

    fn apply(&mut self, edit: &Edit) {
        for _ in 0..edit.backspaces {
            self.preedit.pop();
        }
        self.preedit.push_str(&edit.text);
    }
}
