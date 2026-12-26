import FOMOCore
import WidgetKit
import SwiftUI
import ActivityKit

/// 다이나믹 아일랜드 + 잠금화면 실시간 가격.
struct PriceLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PriceActivityAttributes.self) { context in
            // 잠금화면 배너
            lockScreenView(context)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.attributes.name)
                            .font(.system(size: 15, weight: .bold))
                            .lineLimit(1)
                        Text(context.attributes.ticker)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                            .tracking(0.6)
                    }
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(WK.priceText(usd: context.state.price, in: context.attributes))
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        Text(WK.pctText(context.state.changePct))
                            .font(.system(size: 12, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(WK.changeColor(context.state.changePct >= 0))
                    }
                    .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(WK.isKorean
                         ? "FOMO24 · \(Text(Date(timeIntervalSince1970: context.state.updatedAt), format: .dateTime.hour().minute())) 기준"
                         : "FOMO24 · as of \(Text(Date(timeIntervalSince1970: context.state.updatedAt), format: .dateTime.hour().minute()))")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                }
            } compactLeading: {
                Text(context.attributes.ticker)
                    .font(.system(size: 12, weight: .bold))
                    .lineLimit(1)
            } compactTrailing: {
                // 가격 + 등락률 한 줄. 가격은 단위 축약(₩24.89만·$112.35K), 가격·등락률 모두 소수 2자리.
                // 티커는 리딩에 유지 — 여러 종목 추적 시 식별용.
                HStack(spacing: 2) {
                    Text(WK.compactPriceText(usd: context.state.price, in: context.attributes))
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                    Text(WK.compactPctText(context.state.changePct))
                        .font(.system(size: 10, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(WK.changeColor(context.state.changePct >= 0))
                        .lineLimit(1)
                }
                .minimumScaleFactor(0.6)   // 소수 2자리로 글자가 늘어난 만큼, 긴 값($1,234.56 -12.34%)은 잘림 대신 축소
            } minimal: {
                Circle()
                    .fill(WK.changeColor(context.state.changePct >= 0))
                    .frame(width: 10, height: 10)
            }
            .keylineTint(WK.accent)
        }
    }

    private func lockScreenView(_ context: ActivityViewContext<PriceActivityAttributes>) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(context.attributes.name)
                    .font(.system(size: 16, weight: .bold))
                Text(context.attributes.ticker)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .tracking(0.6)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(WK.priceText(usd: context.state.price, in: context.attributes))
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text(WK.pctText(context.state.changePct))
                    .font(.system(size: 13, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(WK.changeColor(context.state.changePct >= 0))
            }
        }
        .padding(16)
        .activityBackgroundTint(Color(uiColor: .systemBackground).opacity(0.85))
    }
}
