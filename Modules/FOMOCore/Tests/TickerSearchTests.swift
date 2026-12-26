import Testing
@testable import FOMOCore

struct TickerSearchTests {
    private let entries: [Catalog.Entry] = [
        .init(ticker: "NVDA", domain: "nvidia.com", en: "NVIDIA", ko: "엔비디아", ja: "エヌビディア", bybit: nil, bitget: nil),
        .init(ticker: "SMSN", domain: "samsung.com", en: "Samsung Elec.", ko: "삼성전자", ja: "サムスン電子", bybit: nil, bitget: nil),
        .init(ticker: "SKHX", domain: "skhynix.com", en: "SK hynix", ko: "SK하이닉스", ja: "SKハイニックス", bybit: nil, bitget: nil),
        .init(ticker: "TSLA", domain: "tesla.com", en: "Tesla", ko: "테슬라", ja: "テスラ", bybit: nil, bitget: nil),
        .init(ticker: "GOOGL", domain: "google.com", en: "Alphabet", ko: "알파벳(구글)", ja: "アルファベット", bybit: nil, bitget: nil),
        .init(ticker: "HYUNDAI", domain: "hyundai.com", en: "Hyundai Motor", ko: "현대차", ja: "現代自動車", bybit: nil, bitget: nil),
        .init(ticker: "COIN", domain: "coinbase.com", en: "Coinbase", ko: "코인베이스", ja: "コインベース", bybit: nil, bitget: nil),
        .init(ticker: "MU", domain: "micron.com", en: "Micron", ko: "마이크론", ja: "マイクロン", bybit: nil, bitget: nil)
    ]

    private func search(_ query: String) -> [String] { TickerSearch.search(query, in: entries) }

    @Test func 빈_검색어는_빈_결과() {
        #expect(search("").isEmpty)
        #expect(search("  ").isEmpty)
    }

    @Test func 티커는_대소문자_무관() {
        #expect(search("nvda") == ["NVDA"])
        #expect(search("TsL") == ["TSLA"])
    }

    @Test func 이름_일부만_쳐도_찾는다() {
        #expect(search("하이닉") == ["SKHX"])
        #expect(search("삼성") == ["SMSN"])
        #expect(search("sk 하이닉스") == ["SKHX"])      // 공백 무시
    }

    @Test func 다른_언어_이름과_통칭으로도_찾는다() {
        #expect(search("tesla") == ["TSLA"])
        #expect(search("구글") == ["GOOGL"])            // "알파벳(구글)"
        #expect(search("google") == ["GOOGL"])          // 영어 공식명은 Alphabet — 도메인으로 잡는다
        #expect(search("テスラ") == ["TSLA"])
    }

    @Test func 조합_중인_글자도_앞부분_일치() {
        #expect(search("엔빋") == ["NVDA"])             // "엔비디"를 치는 도중
        #expect(search("삼ㅅ") == ["SMSN"])
    }

    @Test func 초성_검색() {
        #expect(search("ㅅㅅㅈㅈ") == ["SMSN"])
        #expect(search("ㅌㅅㄹ") == ["TSLA"])
        #expect(search("ㅎㅇㄴㅅ") == ["SKHX"])
    }

    @Test func 줄임말() {
        #expect(search("삼전") == ["SMSN"])
        #expect(search("현차") == ["HYUNDAI"])
        #expect(search("하닉") == ["SKHX"])
    }

    @Test func 한영_자판을_잘못_둔_입력() {
        #expect(search("ㅜㅍㅇㅁ") == ["NVDA"])          // nvda
        #expect(search("xptmffk") == ["TSLA"])          // 테슬라
        #expect(search("ㅅㄷ니ㅁ") == ["TSLA"])          // tesla
    }

    @Test func 오타는_한두_글자까지_허용() {
        #expect(search("nvdia") == ["NVDA"])            // 글자 빠짐
        #expect(search("테술라") == ["TSLA"])           // 모음 하나 틀림
        #expect(search("삼숭") == ["SMSN"])
        #expect(search("telsa") == ["TSLA"])            // 인접 글자 뒤바뀜
        #expect(search("엔디비아") == ["NVDA"])         // 음절 순서 뒤바뀜 (자모 2개 차이)
    }

    @Test func 짧은_검색어는_오타_허용_안함() {
        #expect(search("xyz").isEmpty)
        #expect(search("tsx").isEmpty)                  // 3글자 — TSLA로 번지지 않는다
    }

    @Test func 제대로_맞는_종목이_있으면_오타_후보는_빼고_가까운_순() {
        // "micro"는 Micron의 앞부분 — 오타 범위의 다른 종목이 섞이지 않는다
        #expect(search("micro") == ["MU"])
        // "s"로 시작(앞부분 일치)이 먼저, 이름 중간 포함(테슬라의 tesla)이 뒤
        let result = search("s")
        #expect(result.prefix(2) == ["SMSN", "SKHX"])
        #expect(result.contains("TSLA"))
    }

    @Test func 전혀_다른_검색어는_결과_없음() {
        #expect(search("비트코인").isEmpty)
        #expect(search("zzzzzz").isEmpty)
    }

    @Test func 편집거리는_구간_시작이_자유() {
        #expect(TickerSearch.editDistance(of: Array("vidia"), inside: Array("nvidia")) == 0)
        #expect(TickerSearch.editDistance(of: Array("nvdia"), inside: Array("nvidia")) == 1)
        #expect(TickerSearch.editDistance(of: Array("ab"), inside: Array("ba")) == 1)
    }
}
