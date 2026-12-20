//
//  SplashScreenView.swift
//  Workout
//
//  Экран загрузки (редизайн): фирменная марка из растущих лайм-баров на глубоком
//  чёрном — то же визуальное направление, что иконка и hero-карточки. Бары
//  «вырастают» при появлении.
//

import CoreHaptics
import SwiftUI

struct SplashScreenView: View {
    @State private var grown = false
    @State private var textIn = false
    @State private var haptics = SplashHaptics()

    // Высоты трёх баров (как на иконке), доли от максимума.
    private let bars: [CGFloat] = [0.5, 0.74, 1.0]
    private let barSpring = Spring(response: 0.6, dampingRatio: 0.7)
    private let barStagger: TimeInterval = 0.08

    var body: some View {
        ZStack {
            // Глубокий чёрный фон с мягким лайм-свечением по центру.
            Color(red: 0.039, green: 0.043, blue: 0.051)
                .ignoresSafeArea()
            RadialGradient(
                colors: [Color.fitGreen.opacity(0.20), .clear],
                center: .center, startRadius: 10, endRadius: 320
            )
            .ignoresSafeArea()

            VStack(spacing: 30) {
                // Марка из баров
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(Array(bars.enumerated()), id: \.offset) { i, h in
                        Capsule()
                            .fill(Color.fitGreen)
                            .frame(width: 22, height: grown ? 96 * h : 8)
                            .animation(
                                .spring(barSpring).delay(Double(i) * barStagger),
                                value: grown
                            )
                    }
                }
                .rotationEffect(.degrees(0))
                .shadow(color: .fitGreen.opacity(0.5), radius: 24)
                .frame(height: 100, alignment: .bottom)

                VStack(spacing: 6) {
                    Text("Тренировки")
                        .font(.system(size: 36, weight: .heavy))
                        .foregroundStyle(.white)
                    Text("Дневник прогрессии веса")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
                .opacity(textIn ? 1 : 0)
                .offset(y: textIn ? 0 : 8)
                .animation(.easeOut(duration: 0.5).delay(0.3), value: textIn)
            }
        }
        .task {
            await haptics.start()
            grown = true
            textIn = true
            haptics.play(bars: bars, spring: barSpring, stagger: barStagger)
        }
    }
}

private final class SplashHaptics {
    private var engine: CHHapticEngine?

    func start() async {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics,
              let engine = try? CHHapticEngine() else { return }
        engine.playsHapticsOnly = true
        engine.isAutoShutdownEnabled = true
        do {
            try await engine.start()
            self.engine = engine
        } catch {
            return
        }
    }

    func play(bars: [CGFloat], spring: Spring, stagger: TimeInterval) {
        guard let engine, !bars.isEmpty else { return }
        let landing = spring.landingTime
        let lastLanding = Double(bars.count - 1) * stagger + landing

        let swell = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.15)
            ],
            relativeTime: 0,
            duration: lastLanding
        )
        let swellCurve = CHHapticParameterCurve(
            parameterID: .hapticIntensityControl,
            controlPoints: [
                .init(relativeTime: 0, value: 0.1),
                .init(relativeTime: lastLanding, value: 0.35)
            ],
            relativeTime: 0
        )
        let taps = bars.enumerated().map { i, height in
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(height)),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(0.3 + 0.4 * height))
                ],
                relativeTime: Double(i) * stagger + landing
            )
        }

        do {
            let pattern = try CHHapticPattern(events: [swell] + taps, parameterCurves: [swellCurve])
            try engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
            engine.notifyWhenPlayersFinished { @Sendable _ in .stopEngine }
        } catch {
            return
        }
    }
}

private extension Spring {
    var landingTime: TimeInterval {
        stride(from: 0, through: settlingDuration, by: 1.0 / 240)
            .first { value(target: 1.0, time: $0) >= 1 } ?? settlingDuration
    }
}

#Preview {
    SplashScreenView()
}
