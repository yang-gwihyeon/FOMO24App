import Foundation

/// 표시 통화. 환율은 Hyperliquid의 FX 선물에서 가져온다.
/// - perUSD: 1 USD = rate 단위 (KRW, JPY)  → localPrice = usd * rate
/// - perUnit: 1 단위 = rate USD (EUR, GBP)  → localPrice = usd / rate
public enum Currency: String, CaseIterable, Identifiable, Sendable {
    case usd, krw, jpy, eur, gbp

    public var id: String { rawValue }

    public enum FXMode: Sendable { case perUSD, perUnit }

    /// 표시 통화에 맞춘 회사명/라벨 언어.
    public var language: AppLanguage {
        switch self {
        case .krw: return .ko
        case .jpy: return .ja
        case .usd, .eur, .gbp: return .en
        }
    }

    public var code: String { rawValue.uppercased() }

    public var symbol: String {
        switch self {
        case .usd: return "$"
        case .krw: return "₩"
        case .jpy: return "¥"
        case .eur: return "€"
        case .gbp: return "£"
        }
    }

    public var flag: String {
        switch self {
        case .usd: return "🇺🇸"
        case .krw: return "🇰🇷"
        case .jpy: return "🇯🇵"
        case .eur: return "🇪🇺"
        case .gbp: return "🇬🇧"
        }
    }

    /// Hyperliquid dex(xyz)에서의 FX 선물 티커. USD는 변환 불필요(nil).
    public var fxTicker: String? {
        switch self {
        case .usd: return nil
        case .krw: return "KRW"
        case .jpy: return "JPY"
        case .eur: return "EUR"
        case .gbp: return "GBP"
        }
    }

    public var mode: FXMode {
        switch self {
        case .krw, .jpy: return .perUSD
        case .eur, .gbp: return .perUnit
        case .usd: return .perUSD
        }
    }

    /// 소수점 자릿수 (원/엔은 정수로 표시)
    public var fractionDigits: Int {
        switch self {
        case .krw, .jpy: return 0
        case .usd, .eur, .gbp: return 2
        }
    }

    /// USD 가격을 이 통화로 환산. 환율이 없거나 0 이하면 USD 그대로 반환한다
    /// (환율 로드 실패 시 빈 화면 대신 달러 표시 — 앱·위젯·라이브 액티비티 공용 규칙).
    public func convert(usd: Double, rate: Double?) -> Double {
        guard fxTicker != nil, let rate, rate > 0 else { return usd }
        switch mode {
        case .perUSD: return usd * rate   // KRW, JPY
        case .perUnit: return usd / rate  // EUR, GBP
        }
    }

    /// 다이나믹 아일랜드 컴팩트 뷰용 축약 가격 (기호 포함).
    /// 컴팩트 영역은 폭이 좁아 큰 수는 통화 언어의 단위로 줄이되, 소수는 항상 2자리까지 보여준다
    /// (1자리로는 가격 움직임이 안 보인다는 사용자 피드백).
    ///   ₩248,900 → "₩24.89만", ¥38,500 → "¥3.85万", $112,345 → "$112.35K", $1,234.5 → "$1,234.50", $45.678 → "$45.68"
    /// 원·엔은 1만 미만이면 정수 그대로(통화 자체에 소수가 없음): ₩9,850 → "₩9,850"
    /// 자릿수를 고정("₩1.00만")하는 이유: 값이 바뀔 때마다 글자 수가 달라지면 아일랜드 폭이 출렁인다.
    /// 단위는 기기 로케일이 아니라 **통화**를 따른다 — ₩에 K, $에 만이 붙는 어색함을 피하고 테스트를 결정적으로 만들기 위해.
    public func compactText(local: Double) -> String {
        let magnitude = Swift.abs(local)
        let sign = local < 0 ? "-" : ""
        let (big, small): (String, String) = {
            switch language {
            case .ko: return ("억", "만")
            case .ja: return ("億", "万")
            case .en: return ("M", "K")
            }
        }()
        let (bigUnit, smallUnit): (Double, Double) = language == .en ? (1_000_000, 1_000) : (100_000_000, 10_000)
        // 축약 임계값: 한/일 통화는 1만, 달러계는 1만(달러 4자리까지는 원문 유지 — "$1,234.56"이 "$1.23K"보다 정확)
        let threshold: Double = 10_000
        /// 소수 2자리 반올림. 반올림 결과가 다음 단위에 닿으면(예: 999.995K → 1000.00K) nil을 돌려 호출부가 단위를 올린다.
        func twoDecimals(_ v: Double, limit: Double) -> String? {
            let rounded = (v * 100).rounded() / 100
            guard rounded < limit else { return nil }
            return String(format: "%.2f", rounded)
        }
        let body: String
        if magnitude >= bigUnit, magnitude >= threshold {
            body = (twoDecimals(magnitude / bigUnit, limit: .infinity) ?? "0") + big
        } else if magnitude >= threshold, let s = twoDecimals(magnitude / smallUnit, limit: bigUnit / smallUnit) {
            body = s + small
        } else if magnitude >= threshold {
            body = "1.00" + big                  // 999.995K 같은 경계값 → 1.00M / 1.00억
        } else {
            let formatter = fractionDigits == 0 ? Self.groupedFormatter : Self.groupedTwoDigitFormatter
            body = formatter.string(from: NSNumber(value: magnitude)) ?? String(format: "%.\(fractionDigits)f", magnitude)
        }
        return sign + symbol + body
    }

    // 뷰 바디에서 포매터를 만들지 않도록 고정 캐시 (CODE_REVIEW.md §7)
    private static let groupedFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        f.locale = Locale(identifier: "en_US")         // 천 단위 구분자 ","로 고정 (POSIX 로케일은 구분자가 비어 있음)
        f.usesGroupingSeparator = true
        return f
    }()

    private static let groupedTwoDigitFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        f.locale = Locale(identifier: "en_US")
        f.usesGroupingSeparator = true
        return f
    }()
}
