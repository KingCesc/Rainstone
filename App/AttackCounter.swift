import SwiftUI

struct AttackInput: Equatable {
    let attack: Int
    let diameter: CGFloat
    let label: String
}

struct AttackCounter: View {
    let input: AttackInput

    var body: some View {
        let diameter = input.diameter
        VStack(spacing: -diameter * 0.05) {
            Image(systemName: "bolt.fill").font(.system(size: diameter * 0.3)).foregroundStyle(Color.brass)
            Text(String(input.attack)).font(.system(size: diameter * 0.46, weight: .bold, design: .rounded))
                .foregroundStyle(Color.parchment)
        }
        .frame(width: diameter, height: diameter)
        .background(Color.ink.opacity(0.92), in: Circle())
        .overlay(Circle().strokeBorder(Color.mist.opacity(0.58), lineWidth: 1))
        .accessibilityElement(children: .ignore).accessibilityLabel(input.label)
    }
}
