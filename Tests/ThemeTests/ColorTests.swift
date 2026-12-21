//
//  ColorTests.swift
//  UnitTest
//
//  Created by Praveen Prabhakar on 03/09/22.
//

import SwiftUI
import Testing

@Suite
struct ColorTests {
    @Test func testHexColor() throws {
        #expect(Color(hex: "#EE4B2B") == Color(.sRGB, red: 238.0 / 255, green: 75.0 / 255, blue: 43.0 / 255))
    }
}
