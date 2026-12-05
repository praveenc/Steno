import Foundation
import CryptoKit
import Testing
@testable import StenoCore

@Suite("AWS SigV4 signing")
struct AWSSigV4Tests {
    /// AWS documentation "derive a signing key" known-answer vector.
    @Test("Signing key matches the AWS known-answer vector")
    func signingKeyKnownAnswer() {
        let key = AWSSigV4.signingKey(
            secret: "wJalrXUtnFEMI/K7MDENG+bPxRfiCYEXAMPLEKEY",
            dateStamp: "20120215",
            region: "us-east-1",
            service: "iam"
        )
        #expect(hex(key) == "f4780e2d9f65fa895f9c67b32ce1baf0b0d8a43505a000a1a9e090d414db404d")
    }

    /// AWS SigV4 test suite "get-vanilla" full-signature known-answer vector.
    @Test("get-vanilla request produces the AWS known-answer Authorization")
    func getVanillaKnownAnswer() {
        let credentials = AWSCredentials(
            accessKeyId: "AKIDEXAMPLE",
            secretAccessKey: "wJalrXUtnFEMI/K7MDENG+bPxRfiCYEXAMPLEKEY"
        )
        let headers = AWSSigV4.sign(
            method: "GET",
            url: URL(string: "https://example.amazonaws.com/")!,
            region: "us-east-1",
            service: "service",
            payload: Data(),
            credentials: credentials,
            date: utcDate(2015, 8, 30, 12, 36, 0),
            includePayloadHashHeader: false
        )
        #expect(headers["X-Amz-Date"] == "20150830T123600Z")
        // No payload hash header when it is not requested.
        #expect(headers["X-Amz-Content-Sha256"] == nil)
        let expected = "AWS4-HMAC-SHA256 "
            + "Credential=AKIDEXAMPLE/20150830/us-east-1/service/aws4_request, "
            + "SignedHeaders=host;x-amz-date, "
            + "Signature=5fa00fa31553b73ebf1942676e86291e8372ff2a2260956d9b8aae1d763fbf31"
        #expect(headers["Authorization"] == expected)
    }

    /// AWS SigV4 test suite "get-vanilla-query-order-key-case" vector: the
    /// query is signed sorted by name.
    @Test("A query string is signed in canonical order")
    func queryKnownAnswer() {
        let headers = AWSSigV4.sign(
            method: "GET",
            url: URL(string: "https://example.amazonaws.com/?Param2=value2&Param1=value1")!,
            region: "us-east-1",
            service: "service",
            payload: Data(),
            credentials: AWSCredentials(accessKeyId: "AKIDEXAMPLE", secretAccessKey: "wJalrXUtnFEMI/K7MDENG+bPxRfiCYEXAMPLEKEY"),
            date: utcDate(2015, 8, 30, 12, 36, 0),
            includePayloadHashHeader: false
        )
        #expect(headers["Authorization"]?.hasSuffix("Signature=b97d918cfa904a5beff61c982a1b6f458b799221646efd99d3219ec94cdf2500") == true)
        let items = [URLQueryItem(name: "b", value: "x+y/z"), URLQueryItem(name: "a", value: "1")]
        #expect(AWSSigV4.canonicalQuery(items) == "a=1&b=x%2By%2Fz")
    }

    @Test("Payload hash header is the SHA256 hex of the body when requested")
    func payloadHashHeader() {
        let payload = Data("{\"hello\":\"world\"}".utf8)
        let headers = AWSSigV4.sign(
            method: "POST",
            url: URL(string: "https://bedrock-runtime.us-west-2.amazonaws.com/model/m/invoke")!,
            region: "us-west-2",
            service: "bedrock",
            payload: payload,
            credentials: AWSCredentials(accessKeyId: "AKID", secretAccessKey: "SECRET"),
            date: utcDate(2026, 7, 18, 10, 0, 0)
        )
        #expect(headers["X-Amz-Content-Sha256"] == sha256Hex(payload))
        #expect(headers["Authorization"]?.contains("x-amz-content-sha256") == true)
    }

    @Test("A session token is signed and returned only when present")
    func sessionTokenHandling() {
        let url = URL(string: "https://bedrock-runtime.us-west-2.amazonaws.com/model/m/invoke")!
        let date = utcDate(2026, 7, 18, 10, 0, 0)
        let base = AWSCredentials(accessKeyId: "AKID", secretAccessKey: "SECRET")
        let withSession = AWSCredentials(accessKeyId: "AKID", secretAccessKey: "SECRET", sessionToken: "TOKEN123")

        let plain = AWSSigV4.sign(method: "POST", url: url, region: "us-west-2", service: "bedrock", payload: Data(), credentials: base, date: date)
        #expect(plain["X-Amz-Security-Token"] == nil)
        #expect(plain["Authorization"]?.contains("x-amz-security-token") == false)

        let temp = AWSSigV4.sign(method: "POST", url: url, region: "us-west-2", service: "bedrock", payload: Data(), credentials: withSession, date: date)
        #expect(temp["X-Amz-Security-Token"] == "TOKEN123")
        #expect(temp["Authorization"]?.contains("x-amz-security-token") == true)
    }

    // MARK: - Helpers

    private func hex(_ data: Data) -> String {
        data.map { String(format: "%02x", $0) }.joined()
    }

    private func sha256Hex(_ data: Data) -> String {
        // Recompute independently of the signer, to check the header value.
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private func utcDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, _ second: Int) -> Date {
        var comps = DateComponents()
        comps.year = year; comps.month = month; comps.day = day
        comps.hour = hour; comps.minute = minute; comps.second = second
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal.date(from: comps)!
    }
}
