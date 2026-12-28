public struct MetadataTag: Hashable, Sendable, Identifiable {
    public let group: String
    public let name: String
    public let value: String
    public var id: String { group + ":" + name }

    public init(group: String, name: String, value: String) {
        self.group = group
        self.name = name
        self.value = value
    }
}
