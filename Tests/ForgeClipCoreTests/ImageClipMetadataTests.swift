import Testing
@testable import ForgeClipCore

struct ImageClipMetadataTests {
    @Test func imageMetadataRoundTripsThroughJSON() throws {
        let metadata = ImageClipMetadata(
            relativePath: "Images/abc123.png",
            pasteboardType: "public.png",
            fileExtension: "png",
            byteCount: 128,
            width: 16,
            height: 8
        )

        let json = try metadata.encodedJSONString()
        let decoded = try ImageClipMetadata(jsonString: json)

        #expect(decoded == metadata)
    }
}
