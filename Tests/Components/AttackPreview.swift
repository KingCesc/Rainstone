import SwiftUI

@main struct AttackPreview {
    @MainActor static func main() throws {
        let samples = [
            AttackInput(attack: 0, diameter: 33, label: "场攻 0"),
            AttackInput(attack: 3, diameter: 35, label: "Board attack 3"),
            AttackInput(attack: 9, diameter: 45, label: "场攻 9"),
            AttackInput(attack: 12, diameter: 46, label: "Board attack 12")
        ]
        for input in samples {
            let image = ImageRenderer(content: AttackCounter(input: input)).cgImage!
            precondition(image.width == Int(input.diameter) && image.height == image.width)
        }
        let preview = HStack {
            ForEach(samples.indices, id: \.self) { index in
                AttackCounter(input: samples[index])
            }
        }.padding().background(Color.ink)
        let renderer = ImageRenderer(content: preview)
        renderer.scale = 2
        let bitmap = NSBitmapImageRep(cgImage: renderer.cgImage!)
        let png = bitmap.representation(using: .png, properties: [:])!
        try png.write(to: URL(fileURLWithPath: ".build/attack-preview.png"))
    }
}
