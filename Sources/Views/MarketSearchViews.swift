import FOMOCore
import SwiftUI

// 마켓 탭 검색 UI와 목록이 비었을 때의 안내. 매칭 규칙은 FOMOCore `TickerSearch`, 상태는 `PriceStore.searchQuery`.

/// 탭 바 자리에 들어가는 검색창. 열리면 바로 키보드가 올라오고, 취소하면 검색어를 지우고 탭 바로 돌아간다.
struct MarketSearchField: View {
    @Environment(PriceStore.self) private var store
    @Binding var isOpen: Bool
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var store = store
        let lang = store.appLanguage
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
                TextField(lang.t("종목명 · 티커 · 초성", "Name or ticker"), text: $store.searchQuery)
                    .font(.pd(15, .regular, relativeTo: .subheadline))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .focused($focused)
                    .accessibilityIdentifier("market.search.field")
                if !store.searchQuery.isEmpty {
                    Button {
                        store.searchQuery = ""
                        focused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(lang.t("검색어 지우기", "Clear search"))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            Button {
                store.searchQuery = ""
                isOpen = false
            } label: {
                Text(lang.t("취소", "Cancel"))
                    .font(.pd(15, .medium, relativeTo: .subheadline))
                    .foregroundStyle(.primary)
                    .fixedSize()
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("market.search.cancel")
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 2)
        .onAppear { focused = true }
    }
}

/// 검색 결과가 없을 때.
struct SearchEmptyView: View {
    @Environment(PriceStore.self) private var store

    var body: some View {
        let lang = store.appLanguage
        VStack(spacing: 14) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 36))
                .foregroundStyle(.tertiary)
            Text(lang.t("검색 결과가 없어요", "No results"))
                .font(.pd(16, .semibold, relativeTo: .headline))
            Text(lang.t("종목명, 티커, 초성(ㅅㅅㅈㅈ)으로 찾아보세요",
                        "Try a company name or ticker"))
                .font(.pd(13, .regular, relativeTo: .subheadline))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(40)
        // 키보드가 올라와 있어도 보이도록 위쪽에 붙인다
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

/// 즐겨찾기 탭이 비었을 때 — 추가 방법 안내 + 전체 목록으로 가는 버튼.
struct FavoritesEmptyView: View {
    @Environment(PriceStore.self) private var store

    var body: some View {
        let lang = store.appLanguage
        VStack(spacing: 14) {
            Image(systemName: "star")
                .font(.system(size: 36))
                .foregroundStyle(.tertiary)
            Text(lang.t("아직 즐겨찾기가 없어요", "No favorites yet"))
                .font(.pd(16, .semibold, relativeTo: .headline))
            Text(lang.t("종목 이름 앞의 ☆를 눌러 추가하세요",
                        "Tap the ☆ next to a name to add one"))
                .font(.pd(13, .regular, relativeTo: .subheadline))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                Haptics.tap()
                store.marketTab = .all
            } label: {
                Text(lang.t("전체 종목 보기", "Browse all"))
                    .font(.pd(14, .semibold, relativeTo: .subheadline))
                    .padding(.horizontal, 22)
                    .padding(.vertical, 10)
                    .background(Theme.accent, in: Capsule())
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("favorites.browseAll")
        }
        .padding(40)
    }
}
