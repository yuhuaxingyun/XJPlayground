import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("soundEnabled") private var soundEnabled = true
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @State private var showingClearRecords = false

    var body: some View {
        NavigationStack {
            Form {
                Section("反馈") {
                    Toggle("音效", isOn: $soundEnabled)
                    Toggle("触感反馈", isOn: $hapticsEnabled)
                }
                Section("隐私") {
                    NavigationLink("隐私政策") { PrivacyPolicyView() }
                    Button("清除本机记录", role: .destructive) { showingClearRecords = true }
                }
                Section("关于") {
                    LabeledContent("版本", value: "1.0")
                    Text("\(GameCatalog.all.count) 款无需账号或网络连接的小游戏。")
                }
            }
            .navigationTitle("设置")
            .toolbar { Button("完成") { dismiss() } }
            .confirmationDialog("清除所有本机游戏记录？", isPresented: $showingClearRecords) {
                Button("清除记录", role: .destructive) { GameCatalog.clearRecords() }
            }
        }
    }
}

private struct PrivacyPolicyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("口袋游乐场隐私政策").font(.largeTitle.bold())
                Text("更新日期：2026 年 11 月 30 日")
                    .font(.subheadline).foregroundStyle(.secondary)
                Text("本应用无需注册账号，不连接游戏服务器，不使用广告或第三方分析服务，也不请求通讯录、相机、麦克风或定位权限。")
                Text("游戏成绩和音效、触感、收藏偏好仅保存在当前设备的应用私有存储中，用于展示记录和恢复设置。开发者及第三方无法通过本应用获取这些数据，本应用不会将其传输或分享给第三方。")
                Text("你可以在设置中选择“清除本机记录”，也可以卸载本应用。卸载后，本应用保存在设备上的成绩和设置随之删除。重新安装后记录从初始状态开始。")
                Text("如将来增加联网、账号或第三方服务，本政策和应用内说明会在上线前更新。")
            }
            .modifier(AdaptivePageStyle(maximumWidth: AdaptiveLayout.readingMaximumWidth))
        }
        .navigationTitle("隐私政策")
    }
}
