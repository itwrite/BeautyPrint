import SwiftUI
import UIKit

struct PrintSettingsView: View {
    @EnvironmentObject private var workspace: DesignWorkspace
    @State private var message: String?
    @State private var showSVGNotice = false
    @State private var showPDFNote = false

    private let paperOptions = ["A4", "A5", "自定义"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 13) {
                Text("打印设置")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(AppTheme.ink)
                    .padding(.top, 8)

                panel {
                    Text("打印预览")
                        .font(.caption)
                        .foregroundStyle(AppTheme.muted)
                        .padding(.bottom, 8)

                    ZStack {
                        Color.white
                        if let photo = workspace.photo {
                            Image(uiImage: printImage(from: photo))
                                .resizable()
                                .scaledToFit()
                                .padding(16)
                        } else {
                            VStack(spacing: 6) {
                                Text("眉形矢量稿")
                                Text("真实尺寸预览")
                            }
                            .font(.caption)
                            .foregroundStyle(Color(red: 0.61, green: 0.44, blue: 0.42))
                            .frame(width: 145, height: 195)
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(style: StrokeStyle(lineWidth: 1, dash: [5])))
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(red: 0.79, green: 0.67, blue: 0.64)))
                        }
                    }
                    .frame(height: 270)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(white: 0.87)))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                panel {
                    settingRow("纸张") {
                        Picker("", selection: $workspace.paperSize) {
                            ForEach(paperOptions, id: \.self) { Text($0).tag($0) }
                        }
                        .labelsHidden()
                        .frame(width: 140)
                    }
                    settingRow("设计宽度") {
                        HStack(spacing: 4) {
                            TextField("60", text: $workspace.widthMM)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                            Text("mm").foregroundStyle(AppTheme.muted)
                        }
                        .frame(width: 140)
                    }
                    settingRow("设计高度") {
                        HStack(spacing: 4) {
                            TextField("25", text: $workspace.heightMM)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                            Text("mm").foregroundStyle(AppTheme.muted)
                        }
                        .frame(width: 140)
                    }
                    settingRow("镜像打印") {
                        Toggle("", isOn: $workspace.mirrorPrint)
                            .labelsHidden()
                            .tint(AppTheme.pink)
                    }

                    Text("正式打印前请使用校准测试页验证打印机缩放比例、纸张进给与输出方向。AirPrint 的设备能力和纸张设置受打印机型号限制。当前纸张毫米值用于界面记录，尚未接入受控校准流程。")
                        .font(.caption2)
                        .foregroundStyle(Color(red: 0.55, green: 0.47, blue: 0.44))
                        .padding(11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(red: 0.97, green: 0.94, blue: 0.93))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .padding(.top, 8)
                }

                if let message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(AppTheme.muted)
                }

                Button {
                    printNow()
                } label: {
                    Text("生成 PDF / 打印")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(workspace.photo == nil ? AppTheme.pink.opacity(0.45) : AppTheme.pink)
                        .clipShape(RoundedRectangle(cornerRadius: 13))
                }
                .disabled(workspace.photo == nil)

                Button {
                    showSVGNotice = true
                } label: {
                    Text("导出 SVG 矢量文件")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color(red: 0.58, green: 0.40, blue: 0.39))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(AppTheme.card)
                        .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color(red: 0.87, green: 0.79, blue: 0.77)))
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                }
            }
            .padding(18)
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationBarHidden(true)
        .alert("矢量导出尚未开通", isPresented: $showSVGNotice) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text("SVG 矢量导出还没有完成，当前不能导出可用文件。")
        }
        .alert("关于 PDF", isPresented: $showPDFNote) {
            Button("继续打印") { presentPrint() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将打开系统打印面板。独立 PDF 文件导出仍在完善，纸张毫米与校准不保证与打印机一致。")
        }
    }

    private func settingRow<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Text(title).font(.subheadline).foregroundStyle(AppTheme.ink)
            Spacer()
            content()
        }
        .padding(.vertical, 8)
    }

    private func panel<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(AppTheme.line, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func printImage(from photo: UIImage) -> UIImage {
        var image = BrowPathDrawing.composePreview(photo: photo, result: workspace.aiResult)
        if workspace.mirrorPrint, let cg = image.cgImage {
            image = UIImage(cgImage: cg, scale: image.scale, orientation: .upMirrored)
        }
        return image
    }

    private func printNow() {
        guard workspace.photo != nil else {
            message = "请先完成设计并添加照片。"
            return
        }
        showPDFNote = true
    }

    private func presentPrint() {
        guard let photo = workspace.photo else { return }
        let image = printImage(from: photo)
        PrintSupport.present(image: image, jobName: workspace.designTitle.isEmpty ? "BeautyPrint 预览" : workspace.designTitle)
        message = "已打开系统打印面板。"
    }
}
