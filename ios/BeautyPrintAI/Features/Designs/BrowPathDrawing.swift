import SwiftUI
import UIKit

enum BrowPathDrawing {
    static func uiBezierPath(from commands: [PathCommandDTO], in size: CGSize) -> UIBezierPath {
        let path = UIBezierPath()
        for command in commands {
            let cmd = (command.cmd ?? "").uppercased()
            switch cmd {
            case "M":
                guard let x = command.x, let y = command.y else { continue }
                path.move(to: CGPoint(x: x * size.width, y: y * size.height))
            case "L":
                guard let x = command.x, let y = command.y else { continue }
                path.addLine(to: CGPoint(x: x * size.width, y: y * size.height))
            case "C":
                guard let x = command.x, let y = command.y,
                      let x1 = command.x1, let y1 = command.y1,
                      let x2 = command.x2, let y2 = command.y2 else { continue }
                path.addCurve(
                    to: CGPoint(x: x * size.width, y: y * size.height),
                    controlPoint1: CGPoint(x: x1 * size.width, y: y1 * size.height),
                    controlPoint2: CGPoint(x: x2 * size.width, y: y2 * size.height)
                )
            default:
                continue
            }
        }
        return path
    }

    static func composePreview(photo: UIImage, result: AiTaskResultDTO?) -> UIImage {
        let size = photo.size
        guard size.width > 1, size.height > 1 else { return photo }

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = photo.scale
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            photo.draw(in: CGRect(origin: .zero, size: size))
            guard let result else { return }

            let color = UIColor(red: 0.35, green: 0.22, blue: 0.12, alpha: 0.85)
            ctx.cgContext.setStrokeColor(color.cgColor)
            ctx.cgContext.setLineWidth(max(2, size.width * 0.008))
            ctx.cgContext.setLineCap(.round)
            ctx.cgContext.setLineJoin(.round)

            if let left = result.leftBrowPath {
                ctx.cgContext.addPath(uiBezierPath(from: left, in: size).cgPath)
                ctx.cgContext.strokePath()
            }
            if let right = result.rightBrowPath {
                ctx.cgContext.addPath(uiBezierPath(from: right, in: size).cgPath)
                ctx.cgContext.strokePath()
            }
        }
    }
}

struct BrowOverlayView: View {
    let result: AiTaskResultDTO?

    var body: some View {
        Canvas { context, size in
            guard let result else { return }
            var style = StrokeStyle(lineWidth: max(2, size.width * 0.008), lineCap: .round, lineJoin: .round)
            _ = style
            if let left = result.leftBrowPath {
                context.stroke(path(from: left, in: size), with: .color(Color(red: 0.35, green: 0.22, blue: 0.12).opacity(0.9)), style: StrokeStyle(lineWidth: max(2, size.width * 0.008), lineCap: .round, lineJoin: .round))
            }
            if let right = result.rightBrowPath {
                context.stroke(path(from: right, in: size), with: .color(Color(red: 0.35, green: 0.22, blue: 0.12).opacity(0.9)), style: StrokeStyle(lineWidth: max(2, size.width * 0.008), lineCap: .round, lineJoin: .round))
            }
        }
        .allowsHitTesting(false)
    }

    private func path(from commands: [PathCommandDTO], in size: CGSize) -> Path {
        var path = Path()
        for command in commands {
            let cmd = (command.cmd ?? "").uppercased()
            switch cmd {
            case "M":
                guard let x = command.x, let y = command.y else { continue }
                path.move(to: CGPoint(x: x * size.width, y: y * size.height))
            case "L":
                guard let x = command.x, let y = command.y else { continue }
                path.addLine(to: CGPoint(x: x * size.width, y: y * size.height))
            case "C":
                guard let x = command.x, let y = command.y,
                      let x1 = command.x1, let y1 = command.y1,
                      let x2 = command.x2, let y2 = command.y2 else { continue }
                path.addCurve(
                    to: CGPoint(x: x * size.width, y: y * size.height),
                    control1: CGPoint(x: x1 * size.width, y: y1 * size.height),
                    control2: CGPoint(x: x2 * size.width, y: y2 * size.height)
                )
            default:
                continue
            }
        }
        return path
    }
}
