//
//  IceColorTests.swift
//  Tests
//

import CoreGraphics
import Foundation

@main
struct IceColorTests {
    static func main() throws {
        var failed = 0
        func check(_ condition: Bool, _ message: String) {
            print("\(condition ? "PASS" : "FAIL"): \(message)")
            if !condition { failed += 1 }
        }

        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let color = CGColor(colorSpace: space, components: [0.25, 0.5, 0.75, 1])!
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        // Round trip.
        let data = try encoder.encode(IceColor(cgColor: color))
        let decoded = try decoder.decode(IceColor.self, from: data)
        let components = decoded.cgColor.components ?? []
        check(components.count == 4 && abs(components[0] - 0.25) < 0.001 && abs(components[1] - 0.5) < 0.001
                && abs(components[2] - 0.75) < 0.001 && abs(components[3] - 1) < 0.001,
              "color survives an encode/decode round trip")

        // A gray space has 1 component + alpha.
        let gray = CGColor(colorSpace: CGColorSpace(name: CGColorSpace.genericGrayGamma2_2)!, components: [0.4, 1])!
        let grayData = try encoder.encode(IceColor(cgColor: gray))
        let grayBack = try decoder.decode(IceColor.self, from: grayData)
        check(grayBack.cgColor.numberOfComponents == 2, "gray color round-trips with 2 components")
        var grayObject = try JSONSerialization.jsonObject(with: grayData) as! [String: Any]
        grayObject["components"] = [0.1, 0.2, 0.3, 1]
        check((try? decoder.decode(IceColor.self, from: JSONSerialization.data(withJSONObject: grayObject))) == nil,
              "4 components for a gray space is rejected")

        // Corrupt component count must throw instead of reading out of bounds.
        var object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        for bad in [[0.1], [0.1, 0.2, 0.3], [0.1, 0.2, 0.3, 1, 1]] as [[Double]] {
            object["components"] = bad
            let corrupt = try JSONSerialization.data(withJSONObject: object)
            check((try? decoder.decode(IceColor.self, from: corrupt)) == nil,
                  "\(bad.count) components for an RGB space is rejected")
        }

        // Invalid ICC data must throw.
        object["components"] = [0.1, 0.2, 0.3, 1]
        object["colorSpace"] = Data([1, 2, 3]).base64EncodedString()
        let badICC = try JSONSerialization.data(withJSONObject: object)
        check((try? decoder.decode(IceColor.self, from: badICC)) == nil, "invalid ICC profile is rejected")

        exit(failed == 0 ? 0 : 1)
    }
}
