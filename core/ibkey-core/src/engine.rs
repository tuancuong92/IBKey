// SPDX-FileCopyrightText: 2000-2005 Pham Kim Long <unikey@gmail.com>
// SPDX-License-Identifier: GPL-2.0-or-later

//! The typing state machine (`ukengine.cpp`).
//!
//! The control flow deliberately follows the original function by function.
//! Methods named after a C++ `process*` function return whether the displayed
//! text has to change; `false` means the key is inserted as is.

use crate::input::{char_type, letter, Action, CharType, KeyEvent, Method};
use crate::syllable::{
    consonants, find_consonants, find_vowels, is_valid_cv, is_valid_cvc, is_vowel, vowels,
};
use crate::tables::{cs, sym, vs, UNICODE};

const BUFFER_SIZE: usize = 128;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Config {
    pub method: Method,
    /// Write oà, uý instead of òa, úy.
    pub modern_style: bool,
    /// Allow marks to be typed after the end of the syllable.
    pub free_marking: bool,
    /// Leave words alone which cannot be Vietnamese. If off, an impossible
    /// letter starts a new syllable.
    pub check_syllable: bool,
}

impl Default for Config {
    fn default() -> Self {
        Config {
            method: Method::Telex,
            modern_style: false,
            free_marking: true,
            check_syllable: true,
        }
    }
}

/// Change to the text before the cursor.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Edit {
    /// Characters to delete.
    pub backspaces: usize,
    /// Text to insert afterwards. If empty after a key press, insert the
    /// typed key itself.
    pub text: String,
}

/// Structure of the word up to a letter.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
enum Form {
    #[default]
    NonVn,
    Empty,
    C,
    V,
    Cv,
    Vc,
    Cvc,
}

#[derive(Clone, Copy, Debug, Default)]
struct Letter {
    form: Form,
    /// Distance back to the end of the initial consonant, the vowels and the
    /// final consonant, or -1.
    c1: i32,
    v: i32,
    c2: i32,
    /// Vowel or consonant sequence ending here, depending on `form`. One
    /// field because the original keeps them in a union.
    seq: i16,
    upper: bool,
    tone: i16,
    /// Lower case symbol without tone, or `NIL`.
    sym: i16,
    key: u8,
}

impl Letter {
    fn set_non_vn(&mut self) {
        self.form = Form::NonVn;
        (self.c1, self.v, self.c2) = (-1, -1, -1);
    }

    fn set_initial_consonant(&mut self, seq: i16) {
        self.form = Form::C;
        (self.c1, self.v, self.c2) = (0, -1, -1);
        self.seq = seq;
    }

    fn set_first_vowel(&mut self, seq: i16) {
        self.form = Form::V;
        (self.c1, self.v, self.c2) = (-1, 0, -1);
        self.seq = seq;
    }

    fn to_char(self) -> char {
        if self.sym == sym::NIL {
            return self.key as char;
        }
        UNICODE[(self.sym - self.upper as i16 + self.tone * 2) as usize]
    }
}

/// Follows the typed word and says how to edit it.
#[derive(Clone, Debug)]
pub struct Engine {
    config: Config,
    letters: [Letter; BUFFER_SIZE],
    /// Index of the last letter, -1 if there is none.
    current: i32,
    /// First changed letter while handling a key.
    change_pos: i32,
    backs: i32,
    /// Ignore `check_syllable` until the end of the word. Set by đ, which is
    /// common in abbreviations.
    single_mode: bool,
    /// `w` typed ư last time. The original never clears this on reset.
    w_is_letter: bool,
    caps_lock: bool,
}

impl Default for Engine {
    fn default() -> Self {
        Self::new(Config::default())
    }
}

fn to_lower(s: i16) -> i16 {
    if s == sym::NIL {
        s
    } else {
        s | 1
    }
}

fn swap_case(s: i16) -> i16 {
    if s == sym::NIL {
        s
    } else {
        s ^ 1
    }
}

/// Finals c, ch, p and t only allow the tones sắc and nặng.
fn is_stop(c: i16) -> bool {
    matches!(c, cs::c | cs::ch | cs::p | cs::t)
}

impl Engine {
    pub fn new(config: Config) -> Self {
        Engine {
            config,
            letters: [Letter::default(); BUFFER_SIZE],
            current: -1,
            change_pos: 0,
            backs: 0,
            single_mode: false,
            w_is_letter: false,
            caps_lock: false,
        }
    }

    pub fn config(&self) -> Config {
        self.config
    }

    /// Changes the settings and forgets the current word.
    pub fn set_config(&mut self, config: Config) {
        self.config = config;
        self.reset();
    }

    /// Forgets the current word.
    pub fn reset(&mut self) {
        self.current = -1;
        self.single_mode = false;
    }

    pub fn at_word_beginning(&self) -> bool {
        self.current < 0 || self.last().form == Form::Empty
    }

    /// Handles a typed ASCII character other than NUL. `caps_lock` is the state of the Caps
    /// Lock key; `key` already has the resulting case. Other characters must
    /// not be passed; they end the word, so call [`Engine::reset`].
    pub fn key(&mut self, key: u8, caps_lock: bool) -> Edit {
        debug_assert!(key.is_ascii() && key != 0);
        self.make_room();
        self.backs = 0;
        self.change_pos = self.current + 1;
        self.caps_lock = caps_lock;

        let mut ev = self.config.method.event(key);
        let mut changed = match ev.action {
            Action::Roof(target) => self.process_roof(&ev, target),
            Action::Hook => self.process_hook(&ev),
            Action::Dd => self.process_dd(&ev),
            Action::Tone(tone) => self.process_tone(&ev, tone),
            Action::TelexW => self.process_telex_w(&mut ev),
            Action::Map(_) => self.process_map_char(&mut ev),
            Action::Append => self.append(&ev),
        };

        if self.current >= 0
            && self.last().form == Form::NonVn
            && ev.char_type == CharType::Vietnamese
            && (!self.config.check_syllable || self.single_mode)
        {
            changed = self.start_new_syllable(&ev);
        }

        if changed {
            self.take_edit()
        } else {
            Edit::default()
        }
    }

    /// Handles the Backspace key. The edit includes the deleted character;
    /// it is empty if there was nothing left to delete here.
    pub fn backspace(&mut self) -> Edit {
        if self.current < 0 {
            return Edit::default();
        }
        self.backs = 0;
        self.change_pos = self.current + 1;
        self.mark_change(self.current);

        if let Some((from, to)) = self.tone_move_on_backspace() {
            self.move_tone(from, to);
        }
        self.current -= 1;
        self.take_edit()
    }

    /// Where the tone has to go when the last vowel is deleted.
    fn tone_move_on_backspace(&self) -> Option<(i32, i32)> {
        let last = self.last();
        if self.current == 0 || matches!(last.form, Form::Empty | Form::NonVn | Form::C) {
            return None;
        }
        let prev = self.at(self.current - 1);
        if !matches!(prev.form, Form::V | Form::Cv) {
            return None;
        }
        let end = self.current - last.v;
        let seq = self.at(end).seq;
        let start = end - vowels(seq).len + 1;
        let from = start + self.tone_offset(seq, end == self.current);
        let to = start + self.tone_offset(prev.seq, true);
        // A tone on the deleted letter goes away with it.
        (self.at(from).tone != 0 && from != to && from != self.current).then_some((from, to))
    }

    // Buffer access. Positions are i32 because they are compared with -1.

    fn at(&self, pos: i32) -> &Letter {
        &self.letters[pos as usize]
    }

    fn at_mut(&mut self, pos: i32) -> &mut Letter {
        &mut self.letters[pos as usize]
    }

    fn last(&self) -> &Letter {
        self.at(self.current)
    }

    /// Drops old words when the buffer is almost full.
    fn make_room(&mut self) {
        if self.current < 0 || self.current as usize + 10 < BUFFER_SIZE {
            return;
        }
        let end = self.current as usize;
        match (end / 2..end).find(|&i| self.letters[i].form == Form::Empty) {
            Some(i) => {
                self.letters.copy_within(i + 1..=end, 0);
                self.current = (end - i - 1) as i32;
            }
            None => self.current = -1,
        }
    }

    fn mark_change(&mut self, pos: i32) {
        if pos < self.change_pos {
            self.backs += self.change_pos - pos;
            self.change_pos = pos;
        }
    }

    fn take_edit(&self) -> Edit {
        let text = (self.change_pos..=self.current)
            .map(|i| self.at(i).to_char())
            .collect();
        Edit {
            backspaces: self.backs as usize,
            text,
        }
    }

    // Helpers for the vowels of the current syllable.

    /// Position and sequence of the last vowel.
    fn last_vowel(&self) -> (i32, i16) {
        let end = self.current - self.last().v;
        (end, self.at(end).seq)
    }

    fn initial_consonant(&self, from: i32) -> i16 {
        match self.at(from).c1 {
            -1 => cs::NIL,
            offset => self.at(from - offset).seq,
        }
    }

    fn final_consonant(&self) -> i16 {
        match self.last().c2 {
            -1 => cs::NIL,
            offset => self.at(self.current - offset).seq,
        }
    }

    /// Which vowel carries the tone. `terminated` means no consonant follows.
    fn tone_offset(&self, seq: i16, terminated: bool) -> i32 {
        let info = vowels(seq);
        if info.len == 1 {
            0
        } else if info.roof_pos != -1 {
            info.roof_pos
        } else if info.hook_pos != -1 {
            // ươ, ươi, ươu
            if matches!(seq, vs::uhoh | vs::uhohi | vs::uhohu) {
                1
            } else {
                info.hook_pos
            }
        } else if info.len == 3
            || (self.config.modern_style && matches!(seq, vs::oa | vs::oe | vs::uy))
            || !terminated
        {
            1
        } else {
            0
        }
    }

    fn move_tone(&mut self, from: i32, to: i32) {
        let tone = self.at(from).tone;
        if from != to && tone != 0 {
            self.mark_change(to);
            self.at_mut(to).tone = tone;
            self.mark_change(from);
            self.at_mut(from).tone = 0;
        }
    }

    fn set_sym(&mut self, pos: i32, sym: i16) {
        self.mark_change(pos);
        self.at_mut(pos).sym = sym;
    }

    /// Looks up the vowel sequence again after a letter was changed.
    fn reread_vowels(&self, start: i32, len: i32) -> i16 {
        let mut v = [sym::NIL; 3];
        for i in 0..len {
            v[i as usize] = self.at(start + i).sym;
        }
        find_vowels(v)
    }

    /// Stores a new vowel sequence and moves the tone to its place.
    fn replace_vowels(&mut self, start: i32, end: i32, tone_pos: i32, seq: i16) {
        let info = vowels(seq);
        for i in 0..info.len {
            self.at_mut(start + i).seq = info.sub[i as usize];
        }
        let new_tone_pos = start + self.tone_offset(seq, end == self.current);
        self.move_tone(tone_pos, new_tone_pos);
    }

    /// The second press of a mark key removes the mark and types the key.
    fn append_after_undo(&mut self, ev: &KeyEvent) -> bool {
        self.single_mode = false;
        self.append(ev);
        true
    }

    // Marks.

    fn process_roof(&mut self, ev: &KeyEvent, target: i16) -> bool {
        if self.current < 0 || self.last().v < 0 {
            return self.append(ev);
        }
        let (end, seq) = self.last_vowel();
        let info = vowels(seq);
        let start = end - (info.len - 1);
        let tone_pos = start + self.tone_offset(seq, end == self.current);

        // ưo, ươ, ưoi, ươi -> uô, uôi
        let from_uho = matches!(seq, vs::uho | vs::uhoh | vs::uhoi | vs::uhohi);
        let mut new_seq = if from_uho {
            find_vowels([sym::u, sym::or, info.v[2]])
        } else {
            info.with_roof
        };

        let undo = new_seq == vs::NIL;
        if undo {
            if info.roof_pos == -1 {
                return self.append(ev);
            }
            let pos = start + info.roof_pos;
            if self.at(pos).sym != target || (!self.config.free_marking && pos != self.current) {
                return self.append(ev);
            }
            let plain = match target {
                sym::ar => sym::a,
                sym::er => sym::e,
                _ => sym::o,
            };
            self.set_sym(pos, plain);
            new_seq = self.reread_vowels(start, info.len);
        } else {
            let new = vowels(new_seq);
            if new.v[new.roof_pos as usize] != target
                || !is_valid_cvc(
                    self.initial_consonant(self.current),
                    new_seq,
                    self.final_consonant(),
                )
            {
                return self.append(ev);
            }
            let pos = if from_uho {
                start
            } else {
                start + new.roof_pos
            };
            if !self.config.free_marking && pos != self.current {
                return self.append(ev);
            }
            if from_uho {
                self.set_sym(start, sym::u);
                self.set_sym(start + 1, sym::or);
            } else {
                self.set_sym(pos, target);
            }
        }

        self.replace_vowels(start, end, tone_pos, new_seq);
        !undo || self.append_after_undo(ev)
    }

    /// Adds a horn to uo and its variants.
    fn process_hook_uo(&mut self, ev: &KeyEvent) -> bool {
        if !self.config.free_marking && self.last().v != 0 {
            return self.append(ev);
        }
        let (end, seq) = self.last_vowel();
        let info = vowels(seq);
        let v = info.v;
        let start = end - (info.len - 1);
        let tone_pos = start + self.tone_offset(seq, end == self.current);
        let mut undo = false;

        let new_seq = if v[0] == sym::u {
            if v[1] == sym::oh {
                // uơ -> ươ
                self.set_sym(start, sym::uh);
                info.with_hook
            } else if matches!(seq, vs::uo | vs::uor)
                && end == self.current
                && (self.last().form == Form::V
                    || (self.last().form == Form::Cv
                        && matches!(self.at(self.current - 2).seq, cs::h | cs::kh | cs::th)))
            {
                // uo -> uơ, alone or after h, kh, th
                self.set_sym(start + 1, sym::oh);
                vs::uoh
            } else {
                // uo -> ươ
                self.set_sym(start, sym::uh);
                self.set_sym(start + 1, sym::oh);
                vowels(info.with_hook).with_hook
            }
        } else if v[1] == sym::o {
            // ưo -> ươ
            self.set_sym(start + 1, sym::oh);
            info.with_hook
        } else {
            // ươ -> uo
            self.set_sym(start, sym::u);
            self.set_sym(start + 1, sym::o);
            undo = true;
            find_vowels([sym::u, sym::o, v[2]])
        };

        self.replace_vowels(start, end, tone_pos, new_seq);
        !undo || self.append_after_undo(ev)
    }

    fn process_hook(&mut self, ev: &KeyEvent) -> bool {
        if self.current < 0 || self.last().v < 0 {
            return self.append(ev);
        }
        let (end, seq) = self.last_vowel();
        let info = vowels(seq);
        if info.len > 1
            && matches!(info.v[0], sym::u | sym::uh)
            && matches!(info.v[1], sym::o | sym::oh | sym::or)
        {
            return self.process_hook_uo(ev);
        }
        let start = end - (info.len - 1);
        let tone_pos = start + self.tone_offset(seq, end == self.current);

        let mut new_seq = info.with_hook;
        let undo = new_seq == vs::NIL;
        if undo {
            if info.hook_pos == -1 {
                return self.append(ev);
            }
            let pos = start + info.hook_pos;
            if !self.config.free_marking && pos != self.current {
                return self.append(ev);
            }
            let plain = match self.at(pos).sym {
                sym::ab => sym::a,
                sym::uh => sym::u,
                _ => sym::o,
            };
            self.set_sym(pos, plain);
            new_seq = self.reread_vowels(start, info.len);
        } else {
            let new = vowels(new_seq);
            let pos = start + new.hook_pos;
            if !is_valid_cvc(
                self.initial_consonant(self.current),
                new_seq,
                self.final_consonant(),
            ) || (!self.config.free_marking && pos != self.current)
            {
                return self.append(ev);
            }
            self.set_sym(pos, new.v[new.hook_pos as usize]);
        }

        self.replace_vowels(start, end, tone_pos, new_seq);
        !undo || self.append_after_undo(ev)
    }

    fn process_tone(&mut self, ev: &KeyEvent, tone: i16) -> bool {
        if self.current < 0 {
            return self.append(ev);
        }
        let last = *self.last();
        let pos = if last.form == Form::C && matches!(last.seq, cs::gi | cs::gin) {
            // gì, gìn: the i counts as a consonant
            if last.seq == cs::gi {
                self.current
            } else {
                self.current - 1
            }
        } else {
            if last.v < 0 {
                return self.append(ev);
            }
            let (end, seq) = self.last_vowel();
            let info = vowels(seq);
            if self.config.check_syllable && !self.config.free_marking && !info.complete {
                return self.append(ev);
            }
            if matches!(last.form, Form::Vc | Form::Cvc)
                && is_stop(last.seq)
                && matches!(tone, 2..=4)
            {
                return self.append(ev);
            }
            end - (info.len - 1) + self.tone_offset(seq, end == self.current)
        };

        let old = self.at(pos).tone;
        if old == 0 && tone == 0 {
            return self.append(ev);
        }
        self.mark_change(pos);
        if old == tone {
            self.at_mut(pos).tone = 0;
            return self.append_after_undo(ev);
        }
        self.at_mut(pos).tone = tone;
        true
    }

    fn process_dd(&mut self, ev: &KeyEvent) -> bool {
        if self.current < 0 {
            return self.append(ev);
        }
        let last = *self.last();

        // Allow đ in abbreviations, unless it follows a vowel.
        if last.form == Form::NonVn
            && last.sym == sym::d
            && (self.current == 0 || !is_vowel(self.at(self.current - 1).sym))
        {
            self.single_mode = true;
            self.set_sym(self.current, sym::dd);
            let pos = self.current;
            self.at_mut(pos).set_initial_consonant(cs::dd);
            return true;
        }

        if last.c1 < 0 {
            return self.append(ev);
        }
        let pos = self.current - last.c1;
        if !self.config.free_marking && pos != self.current {
            return self.append(ev);
        }
        match self.at(pos).seq {
            cs::d => {
                self.set_sym(pos, sym::dd);
                self.at_mut(pos).seq = cs::dd;
                self.single_mode = true;
                true
            }
            cs::dd => {
                self.set_sym(pos, sym::d);
                self.at_mut(pos).seq = cs::d;
                self.append_after_undo(ev)
            }
            _ => self.append(ev),
        }
    }

    // Keys which type a Vietnamese letter.

    fn process_map_char(&mut self, ev: &mut KeyEvent) -> bool {
        if self.caps_lock {
            ev.sym = swap_case(ev.sym);
        }
        self.append(ev);
        if self.current >= 0 && !matches!(self.last().form, Form::Empty | Form::NonVn) {
            return true;
        }
        if self.current < 0 {
            return false;
        }

        // The letter doesn't fit here: type the key itself instead.
        self.current -= 1;
        let undo = self.undo_map_char(ev.sym);
        ev.action = Action::Append;
        ev.char_type = char_type(ev.key);
        ev.sym = letter(ev.key);
        let changed = self.append(ev);
        if undo {
            self.single_mode = false;
        }
        undo || changed
    }

    /// Deletes the last letter if it is `sym`.
    fn undo_map_char(&mut self, sym: i16) -> bool {
        if self.current < 0 {
            return false;
        }
        let last = *self.last();
        if matches!(last.form, Form::Empty | Form::NonVn) || last.sym - last.upper as i16 != sym {
            return false;
        }
        self.mark_change(self.current);
        if last.form == Form::C {
            self.current -= 1;
            return true;
        }
        let (end, seq) = self.last_vowel();
        let start = end - vowels(seq).len + 1;
        let tone_pos = start + self.tone_offset(seq, end == self.current);
        self.current -= 1;
        if self.current >= 0 && matches!(self.last().form, Form::V | Form::Cv) {
            let new_tone_pos = start + self.tone_offset(self.last().seq, true);
            self.move_tone(tone_pos, new_tone_pos);
        }
        true
    }

    fn process_telex_w(&mut self, ev: &mut KeyEvent) -> bool {
        if self.w_is_letter {
            if self.type_w_letter(ev) {
                return true;
            }
            if self.current >= 0 {
                self.current -= 1;
            }
            self.w_is_letter = false;
            return self.process_hook(ev);
        }
        if self.process_hook(ev) {
            return true;
        }
        if self.current >= 0 {
            self.current -= 1;
        }
        self.w_is_letter = true;
        self.type_w_letter(ev)
    }

    fn type_w_letter(&mut self, ev: &mut KeyEvent) -> bool {
        ev.sym = if ev.key == b'W' { sym::Uh } else { sym::uh };
        if self.caps_lock {
            // Undone by process_map_char, `key` already has the right case.
            ev.sym = swap_case(ev.sym);
        }
        ev.char_type = CharType::Vietnamese;
        ev.action = Action::Map(ev.sym);
        self.process_map_char(ev)
    }

    // Plain letters.

    /// Appends the symbol of `ev` (`processAppend`).
    fn append(&mut self, ev: &KeyEvent) -> bool {
        match ev.char_type {
            CharType::Reset => {
                self.reset();
                false
            }
            CharType::WordBreak => {
                self.single_mode = false;
                self.push(ev).set_non_vn();
                self.letters[self.current as usize].form = Form::Empty;
                false
            }
            CharType::Other => {
                self.push(ev).set_non_vn();
                false
            }
            CharType::Vietnamese => {
                let lower = to_lower(ev.sym);
                // u after q and i after g are consonants
                let is_consonant = !is_vowel(ev.sym)
                    || (self.current >= 0
                        && self.last().form == Form::C
                        && ((self.last().seq == cs::q && lower == sym::u)
                            || (self.last().seq == cs::g && lower == sym::i)));
                if is_consonant {
                    self.append_consonant(ev)
                } else {
                    self.append_vowel(ev)
                }
            }
        }
    }

    fn push(&mut self, ev: &KeyEvent) -> &mut Letter {
        self.current += 1;
        let letter = &mut self.letters[self.current as usize];
        letter.sym = to_lower(ev.sym);
        letter.upper = letter.sym != ev.sym;
        letter.key = ev.key;
        letter.tone = 0;
        letter
    }

    fn append_vowel(&mut self, ev: &KeyEvent) -> bool {
        self.push(ev);
        let pos = self.current;
        let vowel = self.at(pos).sym;
        // A letter typed by its own key needs no edit.
        let changed = !ev.key.is_ascii_alphabetic();

        if pos == 0 {
            self.at_mut(pos)
                .set_first_vowel(find_vowels([vowel, sym::NIL, sym::NIL]));
            if changed {
                self.mark_change(pos);
            }
            return changed;
        }

        let prev = *self.at(pos - 1);
        match prev.form {
            Form::Empty => {
                self.at_mut(pos)
                    .set_first_vowel(find_vowels([vowel, sym::NIL, sym::NIL]));
            }
            Form::NonVn | Form::Cvc | Form::Vc => self.at_mut(pos).set_non_vn(),
            Form::V | Form::Cv => {
                let mut seq = prev.seq;
                let old_tone_pos = (pos - 1) - (vowels(seq).len - 1) + self.tone_offset(seq, true);
                let mut completed_uo = false;

                // uơ, ưo + i, u -> ươi, ươu
                if matches!(seq, vs::uoh | vs::uho) && matches!(vowel, sym::i | sym::u) {
                    if seq == vs::uho {
                        self.set_sym(pos - 1, sym::oh);
                        self.at_mut(pos - 1).seq = vs::uhoh;
                    } else {
                        self.set_sym(pos - 2, sym::uh);
                        self.at_mut(pos - 2).seq = vs::uh;
                    }
                    seq = vs::uhoh;
                    completed_uo = true;
                }

                let info = vowels(seq);
                let mut new_seq = match info.len {
                    3 => vs::NIL,
                    2 => find_vowels([info.v[0], info.v[1], vowel]),
                    _ => find_vowels([info.v[0], vowel, sym::NIL]),
                };
                if new_seq != vs::NIL
                    && prev.form == Form::Cv
                    && !is_valid_cv(self.at(pos - 1 - prev.c1).seq, new_seq)
                {
                    new_seq = vs::NIL;
                }

                let letter = self.at_mut(pos);
                if new_seq == vs::NIL {
                    letter.set_non_vn();
                } else {
                    letter.form = prev.form;
                    letter.c1 = if prev.form == Form::Cv {
                        prev.c1 + 1
                    } else {
                        -1
                    };
                    letter.c2 = -1;
                    letter.v = 0;
                    letter.seq = new_seq;

                    let new_tone_pos = (pos - 1) - (info.len - 1) + self.tone_offset(new_seq, true);
                    if self.at(old_tone_pos).tone != 0 && new_tone_pos != old_tone_pos {
                        self.move_tone(old_tone_pos, new_tone_pos);
                        return true;
                    }
                }
                if completed_uo {
                    return true;
                }
            }
            Form::C => {
                let new_seq = find_vowels([vowel, sym::NIL, sym::NIL]);
                let letter = self.at_mut(pos);
                if !is_valid_cv(prev.seq, new_seq) {
                    letter.set_non_vn();
                } else {
                    letter.form = Form::Cv;
                    (letter.c1, letter.v, letter.c2) = (1, 0, -1);
                    letter.seq = new_seq;
                    if prev.seq == cs::gi && prev.tone != 0 {
                        // gì + a -> già
                        self.move_tone(pos - 1, pos);
                        return true;
                    }
                }
            }
        }

        if changed {
            self.mark_change(pos);
        }
        changed
    }

    /// Consonants always look like the typed key, so only side effects on
    /// earlier letters are reported.
    fn append_consonant(&mut self, ev: &KeyEvent) -> bool {
        self.push(ev);
        let pos = self.current;
        let consonant = self.at(pos).sym;
        let alone = find_consonants([consonant, sym::NIL, sym::NIL]);

        if pos == 0 {
            self.at_mut(pos).set_initial_consonant(alone);
            return false;
        }

        let prev = *self.at(pos - 1);
        match prev.form {
            Form::NonVn => self.at_mut(pos).set_non_vn(),
            Form::Empty => self.at_mut(pos).set_initial_consonant(alone),
            Form::V | Form::Cv => {
                let seq = prev.seq;
                // uơ, ưo + consonant -> ươ
                let new_seq = if matches!(seq, vs::uoh | vs::uho) {
                    vs::uhoh
                } else {
                    seq
                };
                let c1 = self.initial_consonant(pos - 1);
                if alone == cs::NIL || !is_valid_cvc(c1, new_seq, alone) {
                    self.at_mut(pos).set_non_vn();
                    return false;
                }
                if seq == vs::uho {
                    self.set_sym(pos - 1, sym::oh);
                    self.at_mut(pos - 1).seq = vs::uhoh;
                } else if seq == vs::uoh {
                    self.set_sym(pos - 2, sym::uh);
                    self.at_mut(pos - 2).seq = vs::uh;
                    self.at_mut(pos - 1).seq = vs::uhoh;
                }

                let letter = self.at_mut(pos);
                if prev.form == Form::V {
                    letter.form = Form::Vc;
                    letter.c1 = -1;
                } else {
                    letter.form = Form::Cvc;
                    letter.c1 = prev.c1 + 1;
                }
                (letter.v, letter.c2) = (1, 0);
                letter.seq = alone;

                let start = (pos - 1) - (vowels(seq).len - 1);
                let old_tone_pos = start + self.tone_offset(seq, true);
                let new_tone_pos = start + self.tone_offset(new_seq, false);
                let moved = self.at(old_tone_pos).tone != 0 && old_tone_pos != new_tone_pos;
                self.move_tone(old_tone_pos, new_tone_pos);
                return moved || new_seq != seq;
            }
            Form::C | Form::Vc | Form::Cvc => {
                // Letters like z have no sequence of their own.
                let mut new_seq = match consonants(prev.seq) {
                    Some(c) if c.len == 1 => find_consonants([c.c[0], consonant, sym::NIL]),
                    Some(c) if c.len == 2 => find_consonants([c.c[0], c.c[1], consonant]),
                    _ => cs::NIL,
                };
                if new_seq != cs::NIL
                    && prev.form != Form::C
                    && !is_valid_cvc(
                        self.initial_consonant(pos - 1),
                        self.at(pos - 1 - prev.v).seq,
                        new_seq,
                    )
                {
                    new_seq = cs::NIL;
                }

                let letter = self.at_mut(pos);
                if new_seq == cs::NIL {
                    letter.set_non_vn();
                } else if prev.form == Form::C {
                    letter.set_initial_consonant(new_seq);
                } else {
                    letter.form = prev.form;
                    letter.c1 = if prev.form == Form::Cvc {
                        prev.c1 + 1
                    } else {
                        -1
                    };
                    (letter.v, letter.c2) = (prev.v + 1, 0);
                    letter.seq = new_seq;
                }
            }
        }
        false
    }

    /// The last letter doesn't fit the word: treat it as the start of a new
    /// one (`processNoSpellCheck`).
    fn start_new_syllable(&mut self, ev: &KeyEvent) -> bool {
        let pos = self.current;
        let letter = self.at_mut(pos);
        if is_vowel(letter.sym) {
            letter.set_first_vowel(find_vowels([letter.sym, sym::NIL, sym::NIL]));
        } else {
            letter.set_initial_consonant(find_consonants([letter.sym, sym::NIL, sym::NIL]));
        }
        if ev.action == Action::Append && ev.key.is_ascii_alphabetic() {
            return false;
        }
        self.mark_change(pos);
        true
    }
}
