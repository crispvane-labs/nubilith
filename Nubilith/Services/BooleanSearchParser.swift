import Foundation

enum BooleanQueryError: LocalizedError, Equatable {
    case unmatchedQuote
    case unmatchedParenthesis
    case emptyParentheses
    case trailingOperator
    case misplacedOperator
    case queryTooComplex

    var errorDescription: String? {
        switch self {
        case .unmatchedQuote:
            return "Unclosed double quote (\"). Close the phrase with \" to run the search."
        case .unmatchedParenthesis:
            return "Unmatched parenthesis. Ensure every '(' has a matching ')'."
        case .emptyParentheses:
            return "Empty parentheses '()' cannot be evaluated."
        case .trailingOperator:
            return "Search query ends with an incomplete operator (AND, OR, NOT, or NEAR)."
        case .misplacedOperator:
            return "An operator (AND, OR, NOT, or NEAR) is missing a search term before or after it."
        case .queryTooComplex:
            return "Search query exceeds maximum complexity limits (256 characters / 64 tokens / 8 nesting levels)."
        }
    }
}

struct BooleanSearchDocument: Sendable {
    let fullText: String
    let fields: [String: String]

    init(fullText: String, fields: [String: String] = [:]) {
        self.fullText = fullText
        self.fields = fields
    }
}

enum BooleanSearchParser {
    static let maxQueryLength = 256
    private static let maxTokens = 64
    private static let maxDepth = 8

    struct NearOperand: Sendable {
        let field: String?
        let pattern: String
    }

    indirect enum Node: Sendable {
        case and(Node, Node)
        case or(Node, Node)
        case not(Node)
        case near(NearOperand, NearOperand, Int)
        case term(field: String?, pattern: String, isPhrase: Bool)
    }

    private enum Token: Equatable {
        case and
        case or
        case not
        case near(Int)
        case lParen
        case rParen
        case phrase(field: String?, text: String)
        case word(field: String?, text: String)
    }

    static func parse(_ rawQuery: String) throws -> Node? {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard trimmed.count <= maxQueryLength else { throw BooleanQueryError.queryTooComplex }

        let tokens = try tokenize(trimmed)
        guard !tokens.isEmpty else { return nil }

        var cursor = ParserCursor(tokens: tokens)
        let root = try cursor.parseOr(depth: 0)
        if !cursor.isAtEnd {
            throw BooleanQueryError.unmatchedParenthesis
        }
        return root
    }

    static func matches(node: Node, document: BooleanSearchDocument) -> Bool {
        switch node {
        case .and(let lhs, let rhs):
            return matches(node: lhs, document: document) && matches(node: rhs, document: document)
        case .or(let lhs, let rhs):
            return matches(node: lhs, document: document) || matches(node: rhs, document: document)
        case .not(let inner):
            return !matches(node: inner, document: document)
        case .near(let left, let right, let maxDistance):
            return matchesProximity(left, right, maxDistance: maxDistance, document: document)
        case .term(let field, let pattern, let isPhrase):
            let target: String
            if let field, let scoped = document.fields[field.lowercased()] {
                target = scoped
            } else if field != nil {
                return false
            } else {
                target = document.fullText
            }
            if isPhrase {
                return fold(target).contains(fold(pattern))
            }
            return matchesWildcardTerm(pattern: pattern, in: target)
        }
    }

    // MARK: - Tokenizer

    private static func tokenize(_ input: String) throws -> [Token] {
        var tokens: [Token] = []
        let chars = Array(input)
        var i = 0

        func push(_ token: Token) throws {
            if tokens.count >= maxTokens {
                throw BooleanQueryError.queryTooComplex
            }
            tokens.append(token)
        }

        while i < chars.count {
            let ch = chars[i]
            if ch.isWhitespace {
                i += 1
                continue
            }

            if ch == "(" {
                try push(.lParen)
                i += 1
                continue
            }

            if ch == ")" {
                try push(.rParen)
                i += 1
                continue
            }

            if ch == "-" && i + 1 < chars.count && !chars[i + 1].isWhitespace {
                try push(.not)
                i += 1
                continue
            }

            if ch == "\"" {
                i += 1
                var phrase = ""
                var closed = false
                while i < chars.count {
                    if chars[i] == "\"" {
                        closed = true
                        i += 1
                        break
                    }
                    phrase.append(chars[i])
                    i += 1
                }
                guard closed else { throw BooleanQueryError.unmatchedQuote }
                if !phrase.isEmpty {
                    try push(.phrase(field: nil, text: phrase))
                }
                continue
            }

            var word = ""
            while i < chars.count && !chars[i].isWhitespace && chars[i] != "(" && chars[i] != ")" {
                if chars[i] == "\"" && word.hasSuffix(":") {
                    let fieldName = String(word.dropLast())
                    i += 1
                    var phrase = ""
                    var closed = false
                    while i < chars.count {
                        if chars[i] == "\"" {
                            closed = true
                            i += 1
                            break
                        }
                        phrase.append(chars[i])
                        i += 1
                    }
                    guard closed else { throw BooleanQueryError.unmatchedQuote }
                    if !phrase.isEmpty {
                        try push(.phrase(field: fieldName, text: phrase))
                    }
                    word = ""
                    break
                }
                word.append(chars[i])
                i += 1
            }

            if word.isEmpty { continue }

            let upper = word.uppercased()
            if upper == "AND" {
                try push(.and)
            } else if upper == "OR" {
                try push(.or)
            } else if upper == "NOT" {
                try push(.not)
            } else if upper.hasPrefix("NEAR/") || upper.hasPrefix("W/") {
                let numPart = upper.split(separator: "/").last.flatMap { Int($0) } ?? 3
                try push(.near(max(1, min(20, numPart))))
            } else if let colonIdx = word.firstIndex(of: ":"), colonIdx != word.startIndex, word.index(after: colonIdx) != word.endIndex {
                let field = String(word[..<colonIdx])
                let val = String(word[word.index(after: colonIdx)...])
                if !val.isEmpty {
                    try push(.word(field: field, text: val))
                }
            } else {
                try push(.word(field: nil, text: word))
            }
        }

        return tokens
    }

    // MARK: - Recursive Descent Parser

    private struct ParserCursor {
        let tokens: [Token]
        var index: Int = 0

        var isAtEnd: Bool { index >= tokens.count }
        var current: Token? { isAtEnd ? nil : tokens[index] }

        mutating func advance() {
            if !isAtEnd { index += 1 }
        }

        mutating func parseOr(depth: Int) throws -> Node {
            if depth > maxDepth { throw BooleanQueryError.queryTooComplex }
            var left = try parseAnd(depth: depth)
            while current == .or {
                advance()
                guard !isAtEnd else { throw BooleanQueryError.trailingOperator }
                let right = try parseAnd(depth: depth)
                left = .or(left, right)
            }
            return left
        }

        mutating func parseAnd(depth: Int) throws -> Node {
            var left = try parseNot(depth: depth)
            while let tok = current {
                if tok == .and {
                    advance()
                    guard !isAtEnd else { throw BooleanQueryError.trailingOperator }
                    let right = try parseNot(depth: depth)
                    left = .and(left, right)
                } else if case .near(let dist) = tok {
                    advance()
                    guard !isAtEnd else { throw BooleanQueryError.trailingOperator }
                    let right = try parseNot(depth: depth)
                    if case .term(let lField, let lPat, _) = left, case .term(let rField, let rPat, _) = right {
                        left = .near(
                            NearOperand(field: lField, pattern: lPat),
                            NearOperand(field: rField, pattern: rPat),
                            dist
                        )
                    } else {
                        left = .and(left, right)
                    }
                } else if tok == .not || tok == .lParen || isTermToken(tok) {
                    let right = try parseNot(depth: depth)
                    left = .and(left, right)
                } else {
                    break
                }
            }
            return left
        }

        mutating func parseNot(depth: Int) throws -> Node {
            if depth > maxDepth { throw BooleanQueryError.queryTooComplex }
            if current == .not {
                advance()
                guard !isAtEnd else { throw BooleanQueryError.trailingOperator }
                let inner = try parseNot(depth: depth + 1)
                return .not(inner)
            }
            return try parsePrimary(depth: depth)
        }

        mutating func parsePrimary(depth: Int) throws -> Node {
            guard let tok = current else {
                throw BooleanQueryError.trailingOperator
            }

            switch tok {
            case .lParen:
                advance()
                if current == .rParen {
                    throw BooleanQueryError.emptyParentheses
                }
                let inner = try parseOr(depth: depth + 1)
                guard current == .rParen else {
                    throw BooleanQueryError.unmatchedParenthesis
                }
                advance()
                return inner
            case .phrase(let field, let text):
                advance()
                return .term(field: field, pattern: text, isPhrase: true)
            case .word(let field, let text):
                advance()
                return .term(field: field, pattern: text, isPhrase: false)
            default:
                throw BooleanQueryError.misplacedOperator
            }
        }

        private func isTermToken(_ token: Token) -> Bool {
            switch token {
            case .word, .phrase: return true
            default: return false
            }
        }
    }

    // MARK: - Bounded Wildcard & Proximity Matchers (Zero ReDoS)

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    private static func matchesWildcardTerm(pattern: String, in text: String) -> Bool {
        let lowerPattern = fold(pattern)
        let lowerText = fold(text)
        guard !lowerPattern.isEmpty else { return false }

        let hasWildcards = lowerPattern.contains("*") || lowerPattern.contains("?") || lowerPattern.contains("#")
        if !hasWildcards {
            return lowerText.contains(lowerPattern)
        }

        let words = extractWords(from: lowerText)
        for word in words {
            if globMatch(pattern: lowerPattern, text: word) {
                return true
            }
        }
        return false
    }

    private static func matchesProximity(
        _ left: NearOperand,
        _ right: NearOperand,
        maxDistance: Int,
        document: BooleanSearchDocument
    ) -> Bool {
        let words = extractWords(from: fold(document.fullText))
        let leftIndices = matchIndices(of: left, in: words, document: document)
        let rightIndices = matchIndices(of: right, in: words, document: document)

        for li in leftIndices {
            for ri in rightIndices where li != ri && abs(li - ri) <= maxDistance + 1 {
                return true
            }
        }
        return false
    }

    private static func matchIndices(of operand: NearOperand, in words: [String], document: BooleanSearchDocument) -> [Int] {
        let pattern = fold(operand.pattern)
        guard !pattern.isEmpty else { return [] }
        if let field = operand.field {
            guard let scoped = document.fields[field.lowercased()],
                  matchesWildcardTerm(pattern: pattern, in: scoped) else {
                return []
            }
        }
        let hasWildcards = pattern.contains("*") || pattern.contains("?") || pattern.contains("#")
        var indices: [Int] = []
        for (idx, word) in words.enumerated() {
            if hasWildcards ? globMatch(pattern: pattern, text: word) : word.contains(pattern) {
                indices.append(idx)
            }
        }
        return indices
    }

    private static func extractWords(from text: String) -> [String] {
        text.components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
    }

    /// O(m * n) dynamic-programming wildcard matcher supporting:
    /// `*` = zero or more characters, `?` = exactly one character, `#` = zero or one character.
    private static func globMatch(pattern: String, text: String) -> Bool {
        let p = Array(pattern)
        let t = Array(text)
        let m = p.count
        let n = t.count
        if m == 0 { return n == 0 }

        var dp = Array(repeating: Array(repeating: false, count: n + 1), count: m + 1)
        dp[0][0] = true

        for i in 1...m {
            if p[i - 1] == "*" || p[i - 1] == "#" {
                dp[i][0] = dp[i - 1][0]
            }
        }

        if n > 0 {
            for i in 1...m {
                for j in 1...n {
                    if p[i - 1] == "*" {
                        dp[i][j] = dp[i - 1][j] || dp[i][j - 1]
                    } else if p[i - 1] == "#" {
                        dp[i][j] = dp[i - 1][j] || dp[i - 1][j - 1]
                    } else if p[i - 1] == "?" || p[i - 1] == t[j - 1] {
                        dp[i][j] = dp[i - 1][j - 1]
                    }
                }
            }
        }

        return dp[m][n]
    }
}
