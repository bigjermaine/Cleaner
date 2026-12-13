//
//  CleanerTests.swift
//  CleanerTests
//
//  Created by Daniel Jermaine on 05/07/2025.
//

import XCTest
@testable import Cleaner

final class MergeConflictCleanerTests: XCTestCase {

    private var cleaner: MergeConflictCleaner!

    override func setUp() {
        super.setUp()
        cleaner = MergeConflictCleaner()
    }

    override func tearDown() {
        cleaner = nil
        super.tearDown()
    }

    func testHeadKeepsFirstSide() {
        let input = """
        func greet() {
            print("Hello")
        <<<<<<< HEAD
            print("Welcome to our app")
        =======
            print("Welcome to the application")
        >>>>>>> feature/greeting
        }
        """

        let expected = """
        func greet() {
            print("Hello")
            print("Welcome to our app")
        }
        """

        assertMechanical(input, resolution: .head, equals: expected)
    }

    func testIncomingKeepsSecondSide() {
        let input = """
        func greet() {
            print("Hello")
        <<<<<<< HEAD
            print("Welcome to our app")
        =======
            print("Welcome to the application")
        >>>>>>> feature/greeting
        }
        """

        let expected = """
        func greet() {
            print("Hello")
            print("Welcome to the application")
        }
        """

        assertMechanical(input, resolution: .incoming, equals: expected)
    }

    func testRemoveAllDropsBothSides() {
        let input = """
        func greet() {
            print("Hello")
        <<<<<<< HEAD
            print("Welcome to our app")
        =======
            print("Welcome to the application")
        >>>>>>> feature/greeting
        }
        """

        let expected = """
        func greet() {
            print("Hello")
        }
        """

        assertMechanical(input, resolution: .removeAll, equals: expected)
    }

    func testMultipleConflictsWithHead() {
        let input = """
        func processData() {
            let data = fetchData()
        <<<<<<< HEAD
            validateData(data)
        =======
            sanitizeData(data)
        >>>>>>> feature/validation

            let processed = transform(data)

        <<<<<<< HEAD
            saveToDatabase(processed)
        =======
            saveToCache(processed)
            saveToDatabase(processed)
        >>>>>>> feature/caching
        }
        """

        let expected = """
        func processData() {
            let data = fetchData()
            validateData(data)

            let processed = transform(data)

            saveToDatabase(processed)
        }
        """

        assertMechanical(input, resolution: .head, equals: expected)
        XCTAssertEqual(cleaner.conflictCount(in: input), 2)
    }

    func testNestedConflictsPreferHeadRecursively() {
        let input = """
        class APIClient {
        <<<<<<< HEAD
            func makeRequest() {
                let url = "https://api.example.com"
        <<<<<<< develop
                let method = "GET"
        =======
                let method = "POST"
        >>>>>>> feature/post-support
                performRequest(url: url, method: method)
            }
        =======
            func executeRequest() {
                let endpoint = "https://api.newservice.com"
                sendRequest(to: endpoint)
            }
        >>>>>>> feature/new-api
        }
        """

        let expected = """
        class APIClient {
            func makeRequest() {
                let url = "https://api.example.com"
                let method = "GET"
                performRequest(url: url, method: method)
            }
        }
        """

        assertMechanical(input, resolution: .head, equals: expected)
    }

    func testNestedConflictsPreferIncomingRecursively() {
        let input = """
        class APIClient {
        <<<<<<< HEAD
            func makeRequest() {
                let url = "https://api.example.com"
        <<<<<<< develop
                let method = "GET"
        =======
                let method = "POST"
        >>>>>>> feature/post-support
                performRequest(url: url, method: method)
            }
        =======
            func executeRequest() {
                let endpoint = "https://api.newservice.com"
                sendRequest(to: endpoint)
            }
        >>>>>>> feature/new-api
        }
        """

        let expected = """
        class APIClient {
            func executeRequest() {
                let endpoint = "https://api.newservice.com"
                sendRequest(to: endpoint)
            }
        }
        """

        assertMechanical(input, resolution: .incoming, equals: expected)
    }

    func testNoConflictsReturnsOriginal() {
        let input = """
        func simpleFunction() {
            print("Hello, World!")
            return "Success"
        }
        """

        assertMechanical(input, resolution: .head, equals: input)
        XCTAssertEqual(cleaner.conflictCount(in: input), 0)
        XCTAssertFalse(cleaner.containsConflictMarkers(input))
    }

    func testOnlyConflictMarkers() {
        let input = """
        <<<<<<< HEAD
        =======
        >>>>>>> feature/test
        """

        assertMechanical(input, resolution: .removeAll, equals: "")
        assertMechanical(input, resolution: .head, equals: "")
        assertMechanical(input, resolution: .incoming, equals: "")
    }

    func testPreservesContentAroundMarkers() {
        let input = """
        import Foundation
        <<<<<<< HEAD
        import UIKit
        =======
        import SwiftUI
        >>>>>>> feature/swiftui

        class ViewController {}
        """

        let headExpected = """
        import Foundation
        import UIKit

        class ViewController {}
        """

        let incomingExpected = """
        import Foundation
        import SwiftUI

        class ViewController {}
        """

        assertMechanical(input, resolution: .head, equals: headExpected)
        assertMechanical(input, resolution: .incoming, equals: incomingExpected)
        XCTAssertTrue(cleaner.containsConflictMarkers(input))
    }

    func testOrphanSeparatorOutsideConflictIsKept() {
        let input = """
        let banner = "======="
        print(banner)
        """

        assertMechanical(input, resolution: .head, equals: input)
    }

    func testPerformanceWithLargeContent() {
        var largeInput = ""
        for i in 0..<1_000 {
            largeInput += """
            func function\(i)() {
                print("Function \(i)")
            <<<<<<< HEAD
                return "version1"
            =======
                return "version2"
            >>>>>>> feature/branch\(i)
            }

            """
        }

        measure {
            _ = cleaner.cleanMechanically(content: largeInput, resolution: .head)
        }
    }

    // MARK: - Helpers

    private func assertMechanical(
        _ input: String,
        resolution: MergeConflictCleaner.ConflictResolution,
        equals expected: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let result = cleaner.cleanMechanically(content: input, resolution: resolution)
        XCTAssertEqual(
            result.trimmingCharacters(in: .whitespacesAndNewlines),
            expected.trimmingCharacters(in: .whitespacesAndNewlines),
            file: file,
            line: line
        )
    }
}
