//
//  SplashScreenView.swift
//  Workout
//
//  Экран загрузки (редизайн): фирменная марка из растущих лайм-баров на глубоком
//  чёрном — то же визуальное направление, что иконка и hero-карточки. Бары
//  «вырастают» при появлении.
//

import SwiftUI

struct SplashScreenView: View {
    @State private var grown = false
    @State private var textIn = false

    // Высоты трёх баров (как на иконке), доли от максимума.
    private let bars: [CGFloat] = [0.5, 0.74, 1.0]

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
                                .spring(response: 0.6, dampingFraction: 0.7)
                                    .delay(Double(i) * 0.08),
                                value: grown
                            )
                    }
                }
                .rotationEffect(.degrees(0))
                .shadow(color: .fitGreen.opacity(0.5), radius: 24)
                .frame(height: 100, alignment: .bottom)

                VStack(spacing: 6) {
                    Text("Тренировки")
                        .font(.system(size: 34, weight: .heavy, design: .rounded))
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
        .onAppear {
            grown = true
            textIn = true
        }
    }
}

#Preview {
    SplashScreenView()
}
