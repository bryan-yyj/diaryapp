#if DEBUG
import SwiftData
import UIKit

/// Debug builds only: fills December with example entries (drawn pictures plus short notes)
/// so the calendar and timeline can be judged by eye. Runs once, and only on an empty diary.
/// Never compiled into a release build, so no sample content can reach the App Store.
enum SampleData {
    private static let seededKey = "debugSampleSeeded"

    private enum Scene { case sunset, rainyMug, hills, night, flowers }

    private struct Sample {
        let day: Int
        let hour: Int
        let minute: Int
        let note: String
        let scene: Scene?
        var locked = false
    }

    private static let samples: [Sample] = [
        Sample(day: 1, hour: 8, minute: 15, note: "The rain made the morning feel slower.", scene: .rainyMug),
        Sample(day: 1, hour: 18, minute: 42, note: "I stayed until the sky went pink.", scene: .sunset),
        Sample(day: 2, hour: 7, minute: 50, note: "Walked the long way in. Cold, but my head felt clearer.", scene: .hills),
        Sample(day: 2, hour: 21, minute: 10, note: "Couldn't sleep. Too many thoughts, none of them bad, just loud. I keep replaying the day: the walk in, the quiet lunch, the way everyone laughed at something I missed. Writing it down helps a little. Tomorrow I want to say yes to one small thing.", scene: nil),
        Sample(day: 4, hour: 16, minute: 30, note: "Found a bench nobody uses. Might make it mine.", scene: .hills),
        Sample(day: 6, hour: 19, minute: 5, note: "Tried to draw the moon and it looks like a potato. Kept it anyway.", scene: .night),
        Sample(day: 9, hour: 22, minute: 20, note: "Private thoughts.", scene: nil, locked: true),
        Sample(day: 11, hour: 15, minute: 40, note: "Flowers outside the bus stop. Somebody planted them on purpose and I love that.", scene: .flowers),
        Sample(day: 13, hour: 9, minute: 0, note: "Test day. Nervous, but also kind of ready?", scene: nil),
        Sample(day: 16, hour: 17, minute: 55, note: "Golden hour again. I keep chasing it.", scene: .sunset),
        Sample(day: 19, hour: 8, minute: 30, note: "Window seat, hot chocolate, nowhere to be.", scene: .rainyMug),
        Sample(day: 19, hour: 20, minute: 15, note: "Stars were out. I forgot my phone and it felt good.", scene: .night),
        Sample(day: 22, hour: 14, minute: 10, note: "Long walk. Happy and a little sad at the same time, which is weird.", scene: .hills),
        Sample(day: 25, hour: 11, minute: 45, note: "Quiet morning. Everyone's asleep and I have the whole house.", scene: nil),
        Sample(day: 28, hour: 16, minute: 20, note: "A new year is coming and I don't know how I feel about it yet.", scene: .flowers)
    ]

    @MainActor
    static func seedIfNeeded(_ context: ModelContext) {
        guard !UserDefaults.standard.bool(forKey: seededKey) else { return }
        UserDefaults.standard.set(true, forKey: seededKey)
        guard ((try? context.fetchCount(FetchDescriptor<Entry>())) ?? 0) == 0 else { return }

        let cal = Calendar.current
        let year = cal.component(.year, from: Date())
        for (index, sample) in samples.enumerated() {
            guard let date = cal.date(from: DateComponents(
                year: year, month: 12, day: sample.day, hour: sample.hour, minute: sample.minute
            )) else { continue }
            let photo = sample.scene.flatMap { PhotoStore.save(render($0, seed: index)) }
            context.insert(Entry(note: sample.note, photoFileName: photo, isLocked: sample.locked, createdAt: date))
        }
        try? context.save()
    }

    // MARK: Drawn pictures

    private static func render(_ scene: Scene, seed: Int) -> UIImage {
        let size = CGSize(width: 1000, height: 750)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let c = ctx.cgContext
            var rng = SeededRNG(seed: seed + 500)
            switch scene {
            case .sunset: drawSunset(c, size, &rng)
            case .rainyMug: drawRainyMug(c, size, &rng)
            case .hills: drawHills(c, size, &rng)
            case .night: drawNight(c, size, &rng)
            case .flowers: drawFlowers(c, size, &rng)
            }
        }
    }

    private static func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> UIColor {
        UIColor(red: r, green: g, blue: b, alpha: a)
    }

    private static func gradient(_ c: CGContext, _ rect: CGRect, _ colors: [UIColor]) {
        guard let g = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: colors.map(\.cgColor) as CFArray,
            locations: nil
        ) else { return }
        c.saveGState()
        c.clip(to: rect)
        c.drawLinearGradient(
            g,
            start: CGPoint(x: rect.midX, y: rect.minY),
            end: CGPoint(x: rect.midX, y: rect.maxY),
            options: []
        )
        c.restoreGState()
    }

    private static func rand(_ range: ClosedRange<CGFloat>, _ rng: inout SeededRNG) -> CGFloat {
        CGFloat.random(in: range, using: &rng)
    }

    private static func drawSunset(_ c: CGContext, _ s: CGSize, _ rng: inout SeededRNG) {
        gradient(c, CGRect(x: 0, y: 0, width: s.width, height: 470),
                 [color(0.55, 0.47, 0.65), color(0.93, 0.52, 0.45), color(1, 0.78, 0.52)])
        for _ in 0..<9 {
            let w = rand(240...520, &rng), h = rand(14...34, &rng)
            c.setFillColor(color(1, 0.72, 0.6, 0.35).cgColor)
            c.fillEllipse(in: CGRect(x: rand(-80...800, &rng), y: rand(80...380, &rng), width: w, height: h))
        }
        c.setFillColor(color(1, 0.9, 0.6).cgColor)
        c.fillEllipse(in: CGRect(x: 458, y: 410, width: 84, height: 84))
        c.setFillColor(color(0.28, 0.22, 0.32).cgColor)
        c.move(to: CGPoint(x: 0, y: 470)); c.addLine(to: CGPoint(x: 0, y: 440))
        c.addCurve(to: CGPoint(x: 330, y: 452), control1: CGPoint(x: 90, y: 425), control2: CGPoint(x: 220, y: 450))
        c.addCurve(to: CGPoint(x: 1000, y: 438), control1: CGPoint(x: 560, y: 456), control2: CGPoint(x: 800, y: 425))
        c.addLine(to: CGPoint(x: 1000, y: 470)); c.closePath(); c.fillPath()
        gradient(c, CGRect(x: 0, y: 470, width: s.width, height: 280),
                 [color(0.92, 0.52, 0.45), color(0.4, 0.3, 0.45)])
        for i in 0..<26 {
            let y = 480 + CGFloat(i) * 10.5
            let w = rand(60...300, &rng) * (1 - CGFloat(i) / 40)
            c.setFillColor(color(1, 0.85, 0.7, 0.25).cgColor)
            c.fill(CGRect(x: 500 - w / 2 + rand(-40...40, &rng), y: y, width: w, height: 3))
        }
    }

    private static func drawRainyMug(_ c: CGContext, _ s: CGSize, _ rng: inout SeededRNG) {
        gradient(c, CGRect(origin: .zero, size: s), [color(0.62, 0.7, 0.55), color(0.88, 0.8, 0.6)])
        for _ in 0..<14 {
            let r = rand(40...110, &rng)
            c.setFillColor(color(1, 0.85, 0.55, 0.25).cgColor)
            c.fillEllipse(in: CGRect(x: rand(0...950, &rng), y: rand(0...330, &rng), width: r, height: r))
        }
        c.setFillColor(color(0.42, 0.29, 0.2).cgColor)
        c.fill(CGRect(x: 0, y: 0, width: 60, height: s.height))
        c.fill(CGRect(x: 0, y: 560, width: s.width, height: 190))
        for _ in 0..<130 {
            let w = rand(5...11, &rng)
            c.setFillColor(color(1, 1, 1, rand(0.25...0.6, &rng)).cgColor)
            c.fillEllipse(in: CGRect(x: rand(70...980, &rng), y: rand(10...545, &rng), width: w, height: w * rand(1.2...2.2, &rng)))
        }
        c.setFillColor(color(0.95, 0.88, 0.74).cgColor)
        c.fill(CGRect(x: 240, y: 380, width: 250, height: 215))
        c.fillEllipse(in: CGRect(x: 240, y: 560, width: 250, height: 70))
        c.setStrokeColor(color(0.95, 0.88, 0.74).cgColor)
        c.setLineWidth(26)
        c.strokeEllipse(in: CGRect(x: 455, y: 420, width: 110, height: 120))
        c.setFillColor(color(0.35, 0.22, 0.14).cgColor)
        c.fillEllipse(in: CGRect(x: 248, y: 360, width: 234, height: 46))
        for p in [CGPoint(x: 300, y: 470), CGPoint(x: 380, y: 520), CGPoint(x: 430, y: 455)] {
            c.setFillColor(color(0.92, 0.62, 0.22).cgColor)
            c.fillEllipse(in: CGRect(x: p.x, y: p.y, width: 24, height: 24))
            c.setFillColor(color(0.5, 0.65, 0.4).cgColor)
            c.fill(CGRect(x: p.x + 10, y: p.y + 24, width: 4, height: 26))
        }
    }

    private static func drawHills(_ c: CGContext, _ s: CGSize, _ rng: inout SeededRNG) {
        gradient(c, CGRect(origin: .zero, size: s), [color(0.72, 0.84, 0.9), color(0.99, 0.93, 0.8)])
        c.setFillColor(color(1, 0.95, 0.75, 0.9).cgColor)
        c.fillEllipse(in: CGRect(x: 720, y: 90, width: 100, height: 100))
        let greens = [color(0.62, 0.74, 0.58), color(0.45, 0.62, 0.48), color(0.3, 0.48, 0.38), color(0.2, 0.34, 0.29)]
        for (i, green) in greens.enumerated() {
            let base = 330 + CGFloat(i) * 105
            let amp = rand(30...70, &rng), phase = rand(0...6, &rng)
            c.setFillColor(green.cgColor)
            c.move(to: CGPoint(x: 0, y: s.height))
            for x in stride(from: CGFloat(0), through: s.width, by: 20) {
                c.addLine(to: CGPoint(x: x, y: base + sin(x / 150 + phase) * amp))
            }
            c.addLine(to: CGPoint(x: s.width, y: s.height)); c.closePath(); c.fillPath()
        }
    }

    private static func drawNight(_ c: CGContext, _ s: CGSize, _ rng: inout SeededRNG) {
        gradient(c, CGRect(origin: .zero, size: s), [color(0.07, 0.09, 0.2), color(0.3, 0.25, 0.42), color(0.55, 0.38, 0.45)])
        for _ in 0..<110 {
            let r = rand(1.5...4.5, &rng)
            c.setFillColor(color(1, 0.97, 0.85, rand(0.4...1, &rng)).cgColor)
            c.fillEllipse(in: CGRect(x: rand(0...1000, &rng), y: rand(0...520, &rng), width: r, height: r))
        }
        c.setFillColor(color(1, 0.96, 0.8).cgColor)
        c.fillEllipse(in: CGRect(x: 690, y: 110, width: 120, height: 120))
        c.setFillColor(color(0.22, 0.2, 0.36).cgColor)
        c.fillEllipse(in: CGRect(x: 720, y: 98, width: 110, height: 110))
        c.setFillColor(color(0.08, 0.1, 0.16).cgColor)
        c.move(to: CGPoint(x: 0, y: 750)); c.addLine(to: CGPoint(x: 0, y: 600))
        c.addCurve(to: CGPoint(x: 1000, y: 580), control1: CGPoint(x: 300, y: 540), control2: CGPoint(x: 700, y: 650))
        c.addLine(to: CGPoint(x: 1000, y: 750)); c.closePath(); c.fillPath()
    }

    private static func drawFlowers(_ c: CGContext, _ s: CGSize, _ rng: inout SeededRNG) {
        gradient(c, CGRect(x: 0, y: 0, width: s.width, height: 360), [color(0.8, 0.88, 0.93), color(1, 0.94, 0.85)])
        gradient(c, CGRect(x: 0, y: 330, width: s.width, height: 420), [color(0.6, 0.76, 0.5), color(0.3, 0.5, 0.35)])
        let petals = [color(0.96, 0.62, 0.65), color(1, 0.84, 0.35), color(0.99, 0.95, 0.9), color(0.96, 0.7, 0.4)]
        for i in 0..<70 {
            let x = rand(10...980, &rng), y = rand(380...730, &rng)
            let r = 12 + (y - 380) / 20
            c.setFillColor(color(0.3, 0.5, 0.32).cgColor)
            c.fill(CGRect(x: x + r * 0.4, y: y + r, width: 4, height: r * 1.6))
            c.setFillColor(petals[i % petals.count].cgColor)
            for k in 0..<5 {
                let a = CGFloat(k) / 5 * .pi * 2
                c.fillEllipse(in: CGRect(x: x + cos(a) * r * 0.6, y: y + sin(a) * r * 0.6, width: r * 0.8, height: r * 0.8))
            }
            c.setFillColor(color(1, 0.8, 0.25).cgColor)
            c.fillEllipse(in: CGRect(x: x + r * 0.25, y: y + r * 0.25, width: r * 0.5, height: r * 0.5))
        }
    }
}
#endif
