import Foundation

extension String {
    /// "springDrive" -> "Spring Drive".
    var titleCasedFromCamelCase: String {
        var result = ""
        for character in self {
            if character.isUppercase, !result.isEmpty { result.append(" ") }
            result.append(character)
        }
        return result.prefix(1).uppercased() + result.dropFirst()
    }
}
