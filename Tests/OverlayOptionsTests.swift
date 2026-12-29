import Foundation

func testOverlayOptionsCompatibility() throws {
    func decode(_ json: String) throws -> OverlayOptions {
        try JSONDecoder().decode(OverlayOptions.self, from: Data(json.utf8))
    }

    let newer = try decode("""
        {"enabled":["attack","future","handOrder"],"opacity":0.65,
         "positions":{"friendlyAttack":[0.25,0.5],"future":[0.75,0.5]}}
        """)
    precondition(newer.enabled == [.attack, .handOrder])
    precondition(newer.opacity == 0.65)
    precondition(newer.positions[OverlayAnchor.friendlyAttack.rawValue] == CGPoint(x: 0.25, y: 0.5))
    precondition(newer.positions["future"] == CGPoint(x: 0.75, y: 0.5))

    let disabled = try decode(#"{"enabled":[]}"#)
    let unknown = try decode(#"{"enabled":["future"]}"#)
    precondition(disabled.enabled.isEmpty && unknown.enabled.isEmpty)
    let legacy = try decode(#"{"opacity":0.8}"#)
    precondition(legacy.enabled == OverlayOptions().enabled && legacy.opacity == 0.8)
}
