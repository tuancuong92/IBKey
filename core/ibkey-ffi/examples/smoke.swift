// Checks the C interface from Swift, see swift-smoke.sh.

func string(_ text: ibk_text) -> String {
    String(decoding: UnsafeBufferPointer(start: text.data, count: text.len), as: UTF8.self)
}

final class Field {
    let session: OpaquePointer
    var document = ""
    var preedit = ""

    init(_ method: ibk_method) {
        var config = ibk_default_config()
        config.method = method.rawValue
        session = ibk_session_new(config)
    }
    deinit { ibk_session_free(session) }

    @discardableResult
    func apply(_ response: ibk_response) -> Bool {
        document += string(response.commit)
        preedit = string(response.preedit)
        return response.consumed
    }
    func type(_ keys: String) {
        for c in keys.unicodeScalars {
            if c == "<" {
                if !apply(ibk_session_backspace(session)) { document.removeLast() }
            } else if !apply(ibk_session_key(session, c.value, false)) {
                document.unicodeScalars.append(c)
            }
        }
    }
}

func check(_ actual: String, _ expected: String) {
    precondition(actual == expected, "got \(actual), expected \(expected)")
    print("ok: \(actual)")
}

let telex = Field(IBK_TELEX)
let simple = Field(IBK_SIMPLE_TELEX)
// Interleaved, sessions must not affect each other.
telex.type("Tieengs Vieetj dduwow")
simple.type("w [a] ")
telex.type("ngfs<f")
simple.type("tuw")
check(telex.document + "|" + telex.preedit, "Tiếng Việt |đườn")
check(simple.document + "|" + simple.preedit, "w [a] |tư")
telex.apply(ibk_session_finish(telex.session))
check(telex.document + "|" + telex.preedit, "Tiếng Việt đườn|")
telex.type("é5as")
check(telex.document + "|" + telex.preedit, "Tiếng Việt đườné5|as")
