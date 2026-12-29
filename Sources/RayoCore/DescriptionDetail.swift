public enum DescriptionDetail: String, Codable, CaseIterable, Sendable {
    case extensive, medium, minimum
    public var instruction: String {
        switch self {
        case .extensive: "For this description, be comprehensive and include all relevant visible details, spatial relationships, text, actions and changes that help the user understand the content."
        case .medium: "For this description, prioritize the main subject and the information needed to understand it. Summarize secondary elements without omitting important visible text or actions."
        case .minimum: "For this description, state only the essential visible information needed to understand the content. Keep the response brief and omit secondary details unless they change the meaning."
        }
    }
}
