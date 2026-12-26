import Foundation

/// 마켓 종목 검색 — 정확히 같지 않아도 찾아준다.
/// 한 종목의 검색 대상은 티커 + 한/영/일 이름 + 로고 도메인("google.com" → "google")이고,
/// 아래 순서로 가까운 것부터 나열한다.
///   1. 일치 · 앞부분 일치 · 포함   "nv" → NVDA, "하이닉" → SK하이닉스, "구글" → 알파벳(구글)
///   2. 초성                        "ㅅㅅㅈㅈ" → 삼성전자
///   3. 줄임말(글자 건너뛰기)       "삼전" → 삼성전자, "현차" → 현대차
///   4. 한/영 자판 실수             "ㅜㅍㅇㅁ" → NVDA, "xptmffk" → 테슬라
///   5. 오타                        "nvdia" → NVIDIA, "테술라" → 테슬라  (1~4에서 하나도 못 찾았을 때만)
/// 한글은 자판 입력 단위의 자모로 풀어서 비교한다 — 조합 중인 글자("엔빋")도 앞부분 일치로 잡히고,
/// 오타 허용 범위를 음절이 아닌 자모 1~2개로 좁게 잡을 수 있다.
public enum TickerSearch {
    /// `entries` 중 `query`에 맞는 종목의 티커를 가까운 순으로 돌려준다. 같은 순위면 입력 순서 유지.
    /// 검색어가 비어 있으면 빈 배열 (호출부가 "검색 안 함"과 구분해서 처리).
    public static func search(_ query: String, in entries: [Catalog.Entry]) -> [String] {
        let needle = Needle(query)
        guard !needle.jamo.isEmpty else { return [] }

        var direct: [(ticker: String, score: Int, order: Int)] = []
        var typo: [(ticker: String, score: Int, order: Int)] = []
        for (order, entry) in entries.enumerated() {
            let keys = entry.searchKeys.map(Key.init)
            if let score = keys.compactMap({ directScore(needle, $0) }).min() {
                direct.append((entry.ticker, score, order))
            } else if needle.typoBudget > 0,
                      let distance = keys.map({ editDistance(of: needle.jamo, inside: $0.jamo) }).min(),
                      distance <= needle.typoBudget {
                typo.append((entry.ticker, distance, order))
            }
        }
        // 제대로 맞는 종목이 하나라도 있으면 오타 후보는 버린다 — "coin"에 "silicon" 같은 잡음이 섞이지 않게.
        let hits = direct.isEmpty ? typo : direct
        return hits.sorted { ($0.score, $0.order) < ($1.score, $1.order) }.map(\.ticker)
    }

    // MARK: - 점수

    /// 오타 없이 맞는 경우의 점수 (작을수록 가깝다). 안 맞으면 nil.
    private static func directScore(_ needle: Needle, _ key: Key) -> Int? {
        if key.jamo == needle.jamo { return 0 }
        if key.jamo.starts(with: needle.jamo) { return 1 }
        if contains(key.jamo, needle.jamo) { return 2 }
        if needle.isInitialsOnly, contains(key.initials, needle.jamo) { return 3 }
        if needle.isHangulSyllables, needle.plain.count >= 2, isSubsequence(needle.plain, of: key.plain) { return 4 }
        if let swapped = needle.keyboardSwapped {
            if key.jamo.starts(with: swapped) { return 5 }
            if contains(key.jamo, swapped) { return 6 }
        }
        return nil
    }

    private static func contains(_ haystack: [Character], _ needle: [Character]) -> Bool {
        guard !needle.isEmpty, haystack.count >= needle.count else { return false }
        return (0...(haystack.count - needle.count)).contains { start in
            haystack[start..<(start + needle.count)].elementsEqual(needle)
        }
    }

    private static func isSubsequence(_ needle: [Character], of haystack: [Character]) -> Bool {
        var remaining = needle[...]
        for character in haystack where character == remaining.first {
            remaining = remaining.dropFirst()
        }
        return remaining.isEmpty
    }

    /// `needle`을 `haystack` 안의 가장 비슷한 구간으로 바꾸는 데 필요한 최소 편집 횟수
    /// (추가·삭제·치환·인접 두 글자 뒤바뀜 각 1회). 구간의 시작·끝은 자유라서 "삼숭"이 "삼성전자"의 앞 두 글자와 비교된다.
    static func editDistance(of needle: [Character], inside haystack: [Character]) -> Int {
        guard !needle.isEmpty else { return 0 }
        guard !haystack.isEmpty else { return needle.count }
        // rows[i][j]: needle 앞 i글자 ↔ haystack의 j번째에서 끝나는 구간. 첫 행이 0이라 시작 위치가 자유.
        var twoBack = [Int](repeating: 0, count: haystack.count + 1)
        var previous = [Int](repeating: 0, count: haystack.count + 1)
        for i in 1...needle.count {
            var current = [Int](repeating: i, count: haystack.count + 1)
            for j in 1...haystack.count {
                let same = needle[i - 1] == haystack[j - 1]
                var best = min(previous[j - 1] + (same ? 0 : 1), previous[j] + 1, current[j - 1] + 1)
                if i > 1, j > 1, needle[i - 1] == haystack[j - 2], needle[i - 2] == haystack[j - 1] {
                    best = min(best, twoBack[j - 2] + 1)
                }
                current[j] = best
            }
            twoBack = previous
            previous = current
        }
        return previous.min() ?? needle.count
    }

    // MARK: - 정규화

    /// 검색 대상 문자열 1개의 비교용 형태.
    private struct Key {
        let plain: [Character]      // 소문자·공백/기호 제거 (한글 음절 유지) — 줄임말 비교용
        let jamo: [Character]       // + 한글을 자모로 풀어쓴 것
        let initials: [Character]   // 한글 음절은 초성만, 나머지는 그대로 ("SK하이닉스" → "skㅎㅇㄴㅅ")

        init(_ text: String) {
            plain = TickerSearch.plain(text)
            jamo = plain.flatMap(TickerSearch.jamo(of:))
            initials = plain.map { TickerSearch.syllableParts($0)?.initial ?? $0 }
        }
    }

    /// 검색어의 비교용 형태.
    private struct Needle {
        let plain: [Character]
        let jamo: [Character]
        /// 자음만 입력 → 초성 검색.
        let isInitialsOnly: Bool
        /// 완성된 한글 음절만 입력 → 줄임말 검색 대상.
        let isHangulSyllables: Bool
        /// 한/영 자판을 잘못 둔 채로 쳤다고 보고 반대 자판으로 바꾼 것. 바꿀 수 없는 글자가 섞여 있으면 nil.
        let keyboardSwapped: [Character]?
        /// 허용할 오타 수. 짧은 검색어는 한 글자만 달라도 다른 종목이라 0.
        let typoBudget: Int

        init(_ query: String) {
            plain = TickerSearch.plain(query)
            jamo = plain.flatMap(TickerSearch.jamo(of:))
            isInitialsOnly = !jamo.isEmpty && jamo.allSatisfy(TickerSearch.consonants.contains)
            isHangulSyllables = !plain.isEmpty && plain.allSatisfy { TickerSearch.syllableParts($0) != nil }
            typoBudget = jamo.count < 4 ? 0 : (jamo.count < 8 ? 1 : 2)

            // 영문 → 자모는 Shift 여부(R=ㄲ)가 필요해서 소문자화 전의 원문으로 변환한다.
            let raw = query.filter { !$0.isWhitespace }
            if !raw.isEmpty, raw.allSatisfy({ $0.isASCII && $0.isLetter }) {
                keyboardSwapped = raw.compactMap { TickerSearch.latinToJamo[$0] ?? TickerSearch.latinToJamo[Character($0.lowercased())] }
            } else if !jamo.isEmpty, jamo.allSatisfy({ TickerSearch.jamoToLatin[$0] != nil }) {
                keyboardSwapped = jamo.compactMap { TickerSearch.jamoToLatin[$0] }
            } else {
                keyboardSwapped = nil
            }
        }
    }

    /// 소문자·전각/악센트 접기 후 글자와 숫자만 남긴다 ("알파벳(구글)" → "알파벳구글", "S&P 500" → "sp500").
    private static func plain(_ text: String) -> [Character] {
        let folded = text.precomposedStringWithCanonicalMapping
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
        return folded.filter { $0.isLetter || $0.isNumber }
    }

    /// 한글 음절·겹자모를 자판 입력 단위의 자모로 푼다 ("봐" → ㅂㅗㅏ, "ㄳ" → ㄱㅅ). 그 외 글자는 그대로.
    private static func jamo(of character: Character) -> [Character] {
        if let parts = syllableParts(character) {
            return [parts.initial] + parts.medial + parts.final
        }
        return compoundJamo[character] ?? [character]
    }

    private static func syllableParts(_ character: Character) -> (initial: Character, medial: [Character], final: [Character])? {
        guard character.unicodeScalars.count == 1, let scalar = character.unicodeScalars.first,
              (0xAC00...0xD7A3).contains(scalar.value) else { return nil }
        let index = Int(scalar.value - 0xAC00)
        return (initials[index / 588], medials[(index % 588) / 28], finals[index % 28])
    }

    private static let initials: [Character] = Array("ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ")
    private static let medials: [[Character]] =
        ["ㅏ", "ㅐ", "ㅑ", "ㅒ", "ㅓ", "ㅔ", "ㅕ", "ㅖ", "ㅗ", "ㅗㅏ", "ㅗㅐ", "ㅗㅣ", "ㅛ", "ㅜ", "ㅜㅓ", "ㅜㅔ", "ㅜㅣ", "ㅠ", "ㅡ", "ㅡㅣ", "ㅣ"]
            .map(Array.init)
    private static let finals: [[Character]] =
        ["", "ㄱ", "ㄲ", "ㄱㅅ", "ㄴ", "ㄴㅈ", "ㄴㅎ", "ㄷ", "ㄹ", "ㄹㄱ", "ㄹㅁ", "ㄹㅂ", "ㄹㅅ", "ㄹㅌ", "ㄹㅍ", "ㄹㅎ",
         "ㅁ", "ㅂ", "ㅂㅅ", "ㅅ", "ㅆ", "ㅇ", "ㅈ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ"]
            .map(Array.init)
    private static let consonants: Set<Character> = Set(initials)
    /// 낱자로 입력된 겹자모 (조합 중 "ㄳ", "ㅘ") → 자판 입력 단위.
    private static let compoundJamo: [Character: [Character]] = [
        "ㄳ": ["ㄱ", "ㅅ"], "ㄵ": ["ㄴ", "ㅈ"], "ㄶ": ["ㄴ", "ㅎ"], "ㄺ": ["ㄹ", "ㄱ"], "ㄻ": ["ㄹ", "ㅁ"], "ㄼ": ["ㄹ", "ㅂ"],
        "ㄽ": ["ㄹ", "ㅅ"], "ㄾ": ["ㄹ", "ㅌ"], "ㄿ": ["ㄹ", "ㅍ"], "ㅀ": ["ㄹ", "ㅎ"], "ㅄ": ["ㅂ", "ㅅ"],
        "ㅘ": ["ㅗ", "ㅏ"], "ㅙ": ["ㅗ", "ㅐ"], "ㅚ": ["ㅗ", "ㅣ"], "ㅝ": ["ㅜ", "ㅓ"], "ㅞ": ["ㅜ", "ㅔ"], "ㅟ": ["ㅜ", "ㅣ"],
        "ㅢ": ["ㅡ", "ㅣ"]
    ]
    /// 두벌식 자판 배열. 대문자는 Shift 조합(쌍자음·ㅒㅖ)만 따로 둔다.
    private static let latinToJamo: [Character: Character] = [
        "q": "ㅂ", "w": "ㅈ", "e": "ㄷ", "r": "ㄱ", "t": "ㅅ", "y": "ㅛ", "u": "ㅕ", "i": "ㅑ", "o": "ㅐ", "p": "ㅔ",
        "a": "ㅁ", "s": "ㄴ", "d": "ㅇ", "f": "ㄹ", "g": "ㅎ", "h": "ㅗ", "j": "ㅓ", "k": "ㅏ", "l": "ㅣ",
        "z": "ㅋ", "x": "ㅌ", "c": "ㅊ", "v": "ㅍ", "b": "ㅠ", "n": "ㅜ", "m": "ㅡ",
        "Q": "ㅃ", "W": "ㅉ", "E": "ㄸ", "R": "ㄲ", "T": "ㅆ", "O": "ㅒ", "P": "ㅖ"
    ]
    /// 반대 방향. 검색 대상은 소문자로 접혀 있으므로 Shift 조합 자모도 소문자 키로 돌린다 (ㅃ → q).
    private static let jamoToLatin: [Character: Character] =
        Dictionary(latinToJamo.map { ($0.value, Character($0.key.lowercased())) }, uniquingKeysWith: { first, _ in first })
}

extension Catalog.Entry {
    /// 검색 대상 문자열. 도메인의 첫 마디는 공식 이름과 다른 통칭을 잡아준다 ("google.com" → Alphabet).
    var searchKeys: [String] {
        let domainLabel = domain.split(separator: ".").first.map(String.init) ?? ""
        return [ticker, ko, en, ja, domainLabel].filter { !$0.isEmpty }
    }
}
