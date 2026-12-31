use ibkey_core::{Config, Method, Session};

fn config(method: Method) -> Config {
    Config {
        method,
        ..Config::default()
    }
}

/// Types into an empty document, `<` is Backspace. Returns the document
/// followed by the unfinished word.
fn type_with(config: Config, keys: &str) -> String {
    let mut session = Session::new(config);
    let mut document = String::new();
    for c in keys.chars() {
        if c == '<' {
            if !session.backspace() {
                document.pop();
            }
            continue;
        }
        let response = session.key(c, false);
        document.push_str(&response.commit);
        if !response.consumed {
            document.push(c);
        }
    }
    document + session.preedit()
}

fn telex(keys: &str) -> String {
    type_with(config(Method::Telex), keys)
}

fn simple(keys: &str) -> String {
    type_with(config(Method::SimpleTelex), keys)
}

#[test]
fn telex_table() {
    let (mut count, mut skipped) = (0, 0);
    for check_syllable in [false, true] {
        let config = Config {
            check_syllable,
            ..config(Method::Telex)
        };
        for line in include_str!("telex.txt")
            .lines()
            .filter(|l| !l.starts_with('#'))
        {
            let (keys, expected) = line.split_once(' ').unwrap();
            count += 1;
            // The syllable rules don't know oóc and oòng (soóc, xoong), so
            // these take no tone, in the C++ engine as well.
            let rime = keys.strip_prefix("oooc").or(keys.strip_prefix("ooong"));
            if check_syllable && rime.is_some_and(|r| r.starts_with(['s', 'f', 'r', 'x', 'j'])) {
                skipped += 1;
                continue;
            }
            assert_eq!(type_with(config, keys), expected, "{keys}, {config:?}");
        }
    }
    assert_eq!((count, skipped), (2 * 1307, 14));
}

#[test]
fn sentences() {
    assert_eq!(
        telex("Tieengs Vieetj, dduwowngf phoos Haf Nooij! Nguyeenx Hueej quoocs"),
        "Tiếng Việt, đường phố Hà Nội! Nguyễn Huệ quốc"
    );
    assert_eq!(telex("TIEENGS VIEETJ"), "TIẾNG VIỆT");
    // Marks at the end of the word
    assert_eq!(telex("duongwdf nghiengex toansf"), "đường nghiễng toàn");
    assert_eq!(simple("Tieengs Vieetj dduwowngf"), "Tiếng Việt đường");
}

#[test]
fn undo_marks() {
    assert_eq!(telex("ass"), "as");
    assert_eq!(telex("aaa"), "aa");
    assert_eq!(telex("ddd"), "dd");
    assert_eq!(telex("asz"), "a");
}

#[test]
fn methods_differ() {
    assert_eq!(telex("[ ] t][ngf"), "ơ ư tường");
    assert_eq!(simple("a[0]"), "a[0]");
    assert_eq!(simple("tuw"), "tư");
}

#[test]
fn style() {
    let modern = Config {
        modern_style: true,
        ..Config::default()
    };
    assert_eq!(telex("hoaf thuys"), "hòa thúy");
    assert_eq!(type_with(modern, "hoaf thuys"), "hoà thuý");
}

#[test]
fn z_words() {
    for (keys, expected) in [
        ("zz", "zz"),
        ("zt", "zt"),
        ("zza<z", "zzz"),
        ("za<z", "zz"),
        ("zoo", "zô"),
        ("zee", "zê"),
        ("zawcs", "zắc"),
        ("zaayj", "zậy"),
        ("dzoo", "dzô"),
        ("dzoos", "dzố"),
        ("azz", "azz"),
        ("bazt", "bazt"),
        ("azs", "azs"),
        ("bazs", "bazs"),
        ("baizs", "baizs"),
        ("ddzz", "đzz"),
        ("basz", "ba"),
        ("baszz", "baz"),
    ] {
        assert_eq!(telex(keys), expected, "{keys}");
    }
}

#[test]
fn backspace() {
    assert_eq!(telex("vieetj<<"), "vi");
    assert_eq!(telex("toans<"), "tóa");
    assert_eq!(telex("xin <<n"), "xin");
    assert_eq!(telex("a<<b"), "b");
}

#[test]
fn numbers_and_symbols_pass_through() {
    assert_eq!(telex("5as 12 a1s"), "5as 12 a1s");
    let mut session = Session::default();
    assert!(!session.key(' ', false).consumed);
    assert!(!session.key('5', false).consumed);
    assert!(!session.key('é', false).consumed);
    assert_eq!(session.preedit(), "");
}

#[test]
fn other_characters_end_the_word() {
    let mut session = Session::default();
    session.key('a', false);
    session.key('s', false);
    let response = session.key('é', false);
    assert_eq!((response.consumed, response.commit.as_str()), (false, "á"));
    assert_eq!(session.preedit(), "");
}

#[test]
fn caps_lock_brackets_type_capitals() {
    let mut session = Session::default();
    session.key('[', true);
    assert_eq!(session.preedit(), "Ơ");
}

#[test]
fn long_words() {
    let keys = "x".repeat(400);
    assert_eq!(telex(&keys), keys);
    let mut session = Session::default();
    keys.chars().for_each(|c| drop(session.key(c, false)));
    (0..400).for_each(|_| assert!(session.backspace()));
    assert_eq!(session.preedit(), "");
    assert!(!session.backspace());
}
