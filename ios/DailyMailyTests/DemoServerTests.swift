import XCTest
@testable import DailyMaily

/// Demo-Modus: gleiche Zahlen und gleiche Tagesfrage wie die Webseite (docs/demo.js).
final class DemoServerTests: XCTestCase {
    func testSeededRandomMatchesWeb() {
        let rnd = DemoServer.seededRandom(2026)
        XCTAssertEqual(rnd(), 0.45540769933722913, accuracy: 1e-15)
        XCTAssertEqual(rnd(), 0.30849614599719644, accuracy: 1e-15)
        XCTAssertEqual(rnd(), 0.6611574492417276, accuracy: 1e-15)
    }

    func testHashMatchesWeb() {
        XCTAssertEqual(DemoServer.hashStr("2026-12-14Welche Farbe hat deine Hose heute? 👖"), 2871995510)
    }

    func testParseQuestions() {
        let qs = DemoServer.parseQuestions("# Kommentar\n\n👖 | Hose? | Blau; Grau\n💬 | Ein Wort? |\n | | \n")
        XCTAssertEqual(qs.count, 2)
        XCTAssertEqual(qs[0].options, ["Blau", "Grau"])
        XCTAssertNil(qs[1].options)
    }

    func testDateHelpers() {
        XCTAssertEqual(DemoServer.addDays("2026-12-31", 1), "2027-01-01")
        XCTAssertEqual(DemoServer.dayIndex("1970-01-02"), 1)
    }

    /// Ganzer Ablauf gegen den Demo-Server: Spoilerschutz, Gast antwortet, Ergebnisse da.
    func testGuestFlow() async throws {
        let defaults = UserDefaults(suiteName: "demo.test.\(UUID().uuidString)")!
        let demo = DemoServer(defaults: defaults, bundle: .main)
        func call(_ method: String, _ path: String, _ body: [String: String]? = nil, guest: String? = nil) async throws -> (Int, [String: Any]) {
            var req = URLRequest(url: DemoServer.baseURL.appendingPathComponent(path))
            req.httpMethod = method
            if let body { req.httpBody = try JSONSerialization.data(withJSONObject: body) }
            if let guest { req.setValue(guest, forHTTPHeaderField: "X-Guest-Id") }
            let (data, resp) = try await demo.send(req)
            return (resp.statusCode, try JSONSerialization.jsonObject(with: data) as! [String: Any])
        }
        let (s1, today) = try await call("GET", "api/today")
        XCTAssertEqual(s1, 200)
        XCTAssertTrue(today["stats"] is NSNull)
        let q = today["question"] as! [String: Any]
        let answer = (q["options"] as? [String])?.first ?? "Super"
        let (s2, after) = try await call("POST", "api/answer", ["answer": answer, "guestName": "Testgast", "guestCity": "Wien"])
        XCTAssertEqual(s2, 200)
        XCTAssertEqual(after["myAnswer"] as? String, answer)
        let gid = after["guestId"] as! String
        let (s3, _) = try await call("POST", "api/answer", ["answer": answer, "guestName": "Testgast", "guestCity": "Wien"], guest: gid)
        XCTAssertEqual(s3, 409)
        let (s4, again) = try await call("GET", "api/today", guest: gid)
        XCTAssertEqual(s4, 200)
        XCTAssertNotNil(again["stats"] as? [[String: Any]])
    }
}
