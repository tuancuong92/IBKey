//! Types the arguments: `cargo run --example type -- "tieengs Vieetj"`

use ibkey_core::{Config, Method, Session};

fn main() {
    for keys in std::env::args().skip(1) {
        println!("{keys}");
        for method in [Method::Telex, Method::SimpleTelex] {
            for check_syllable in [true, false] {
                let mut session = Session::new(Config {
                    method,
                    check_syllable,
                    ..Config::default()
                });
                let mut text = String::new();
                for c in keys.chars() {
                    let response = session.key(c, false);
                    text.push_str(&response.commit);
                    if !response.consumed {
                        text.push(c);
                    }
                }
                text.push_str(session.preedit());
                println!("  {method:?}, check_syllable {check_syllable}: {text}");
            }
        }
    }
}
