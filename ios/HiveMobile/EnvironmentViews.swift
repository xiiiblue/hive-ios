import SwiftUI
import UIKit

private enum EnvironmentStyle {
    static let background = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let field = Color(uiColor: .tertiarySystemFill)
    static let line = Color(uiColor: .separator).opacity(0.46)
    static let gold = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 0.8, blue: 0.38, alpha: 1)
            : UIColor(red: 0.50, green: 0.36, blue: 0.10, alpha: 1)
    })
    static let goldBackground = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.20, green: 0.16, blue: 0.09, alpha: 1)
            : UIColor(red: 1, green: 0.97, blue: 0.89, alpha: 1)
    })
}

struct EnvironmentManagementView: View {
    let entries: [Environment]
    let currentID: UUID?
    let close: (() -> Void)?
    let open: (Environment) -> Void
    let add: () -> Void
    let edit: (Environment) -> Void
    let remove: (Environment) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                if let close {
                    Button(action: close) {
                        Image(systemName: "arrow.left")
                            .font(.body.weight(.semibold))
                            .frame(minWidth: 44, minHeight: 44)
                            .background(EnvironmentStyle.field, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("返回工作台")
                }
                Spacer()
                Button(action: add) {
                    Label("添加环境", systemImage: "plus")
                }
                .buttonStyle(EnvironmentButtonStyle(prominent: true, expands: false))
            }
            Text("环境管理")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            ScrollView {
                LazyVStack(spacing: 10) {
                    if entries.isEmpty {
                        Text("添加团队提供的HiveOS工作台地址。")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(18)
                            .background(EnvironmentStyle.card, in: RoundedRectangle(cornerRadius: 18))
                    }
                    ForEach(entries) { entry in
                        EnvironmentCard(
                            entry: entry, current: entry.id == currentID,
                            open: { open(entry) }, edit: { edit(entry) }, remove: { remove(entry) }
                        )
                    }
                }
                .padding(.bottom, 16)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(EnvironmentStyle.background.ignoresSafeArea())
    }
}

struct EnvironmentSwitcher: View {
    let entries: [Environment]
    let currentID: UUID?
    let open: (Environment) -> Void
    let manage: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("切换环境")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(entries) { entry in
                        EnvironmentCard(entry: entry, current: entry.id == currentID) { open(entry) }
                    }
                }
            }
            Button("管理服务器", action: manage)
                .buttonStyle(EnvironmentButtonStyle(prominent: false))
        }
        .padding(20)
        .padding(.top, 8)
        .background(EnvironmentStyle.background.ignoresSafeArea())
    }
}

private struct EnvironmentCard: View {
    let entry: Environment
    let current: Bool
    let open: () -> Void
    var edit: (() -> Void)?
    var remove: (() -> Void)?

    var body: some View {
        HStack(spacing: 6) {
            Button(action: open) {
                HStack(spacing: 12) {
                    Image(systemName: "server.rack")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(current ? EnvironmentStyle.gold : Color.secondary)
                        .frame(width: 42, height: 42)
                        .background(current ? EnvironmentStyle.gold.opacity(0.13) : EnvironmentStyle.field,
                                    in: RoundedRectangle(cornerRadius: 12))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(entry.name).font(.headline).lineLimit(2)
                            if current {
                                Text("当前")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(EnvironmentStyle.gold)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(EnvironmentStyle.gold.opacity(0.13), in: Capsule())
                                    .fixedSize()
                            }
                        }
                        Text(entry.address.absoluteString)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if current && edit == nil {
                        Image(systemName: "checkmark")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(EnvironmentStyle.gold)
                            .accessibilityHidden(true)
                    }
                }
                .frame(minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(entry.name)
            .accessibilityValue(entry.address.absoluteString)
            .accessibilityAddTraits(current ? .isSelected : [])

            if let edit, let remove {
                Menu {
                    Button("编辑环境", systemImage: "pencil", action: edit)
                    Button("移除环境", systemImage: "trash", role: .destructive, action: remove)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 44, height: 44)
                        .background(EnvironmentStyle.field, in: RoundedRectangle(cornerRadius: 13))
                }
                .accessibilityLabel("\(entry.name)的更多操作")
            }
        }
        .padding(12)
        .background(current ? EnvironmentStyle.goldBackground : EnvironmentStyle.card,
                    in: RoundedRectangle(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(current ? EnvironmentStyle.gold.opacity(0.22) : EnvironmentStyle.line)
                .allowsHitTesting(false)
        }
    }
}

struct ConnectionEditor: View {
    private enum Field: Hashable {
        case name, address
    }

    let old: Environment?
    let cancel: () -> Void
    let save: (String, String) throws -> Void
    @State private var name: String
    @State private var address: String
    @State private var error: String?
    @FocusState private var focus: Field?

    init(old: Environment?, cancel: @escaping () -> Void, save: @escaping (String, String) throws -> Void) {
        self.old = old
        self.cancel = cancel
        self.save = save
        _name = State(initialValue: old?.name ?? "")
        _address = State(initialValue: old?.address.absoluteString ?? "")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(old == nil ? "添加环境" : "编辑环境")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                field("环境名称") {
                    TextField("例如：开发环境", text: $name)
                        .focused($focus, equals: .name)
                        .accessibilityLabel("环境名称")
                }
                field("工作台地址") {
                    HStack {
                        TextField("https://hive.example.com/", text: $address)
                            .focused($focus, equals: .address)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityLabel("工作台地址")
                        if !address.isEmpty {
                            Button { address = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                                    .frame(minWidth: 44, minHeight: 44)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("清空地址")
                        }
                    }
                }
                #if INTERNAL_TESTFLIGHT
                Text("内测版支持http://和https://，默认使用HTTPS。HTTP会明文传输登录信息。")
                    .font(.footnote).foregroundStyle(.secondary)
                #endif
                if let error {
                    Text(error).font(.footnote).foregroundStyle(.red)
                }
                HStack(spacing: 10) {
                    Button("取消") {
                        focus = nil
                        cancel()
                    }
                    .buttonStyle(EnvironmentButtonStyle(prominent: false))
                    Button("保存并连接") {
                        focus = nil
                        do { try save(name, address) }
                        catch { self.error = error.localizedDescription }
                    }
                    .buttonStyle(EnvironmentButtonStyle(prominent: true))
                }
            }
            .padding(20)
            .padding(.top, 8)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .background(EnvironmentStyle.background.ignoresSafeArea())
    }

    private func field<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            content()
                .padding(.leading, 14)
                .padding(.trailing, 7)
                .frame(minHeight: 52)
                .background(EnvironmentStyle.card, in: RoundedRectangle(cornerRadius: 14))
        }
    }
}

struct ConnectionFailureView: View {
    let message: String
    let retry: () -> Void
    let switchEnvironment: () -> Void

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(EnvironmentStyle.background.ignoresSafeArea())
    }

    private var content: some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.exclamationmark")
                .font(.title.weight(.medium))
                .foregroundStyle(EnvironmentStyle.gold)
                .accessibilityHidden(true)
            Text(message)
                .font(.title3.bold())
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 10) {
                Button("重试", action: retry)
                    .buttonStyle(EnvironmentButtonStyle(prominent: true))
                Button("更换服务器", action: switchEnvironment)
                    .buttonStyle(EnvironmentButtonStyle(prominent: false))
            }
            .frame(maxWidth: 320)
        }
        .padding(24)
    }
}

private struct EnvironmentButtonStyle: ButtonStyle {
    let prominent: Bool
    var expands = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(prominent ? Color(uiColor: .systemBackground) : Color.primary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: expands ? .infinity : nil, minHeight: 46)
            .background(prominent ? Color.primary : EnvironmentStyle.card, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                if !prominent {
                    RoundedRectangle(cornerRadius: 14).strokeBorder(EnvironmentStyle.line).allowsHitTesting(false)
                }
            }
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}
