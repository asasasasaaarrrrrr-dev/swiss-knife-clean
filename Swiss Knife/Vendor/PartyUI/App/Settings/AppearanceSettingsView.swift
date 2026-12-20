
import SwiftUI
import UIKit

// MARK: - Accent Color Storage

enum AccentColorStore {
    static let storageKey = "customAccentHex"
    static let defaultHex = "#0A84FF"

    static func color(from hex: String) -> Color {
        let cleaned = hex
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")

        guard let value = UInt64(cleaned, radix: 16) else {
            return Color(red: 10.0 / 255.0, green: 132.0 / 255.0, blue: 1.0)
        }

        let red = Double((value >> 16) & 0xFF) / 255.0
        let green = Double((value >> 8) & 0xFF) / 255.0
        let blue = Double(value & 0xFF) / 255.0

        return Color(red: red, green: green, blue: blue)
    }

    static func hex(from color: Color) -> String {
        let uiColor = UIColor(color)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0

        guard uiColor.getRed(
            &red,
            green: &green,
            blue: &blue,
            alpha: &alpha
        ) else {
            return defaultHex
        }

        return String(
            format: "#%02X%02X%02X",
            Int(red * 255),
            Int(green * 255),
            Int(blue * 255)
        )
    }
}

// MARK: - Appearance Settings

struct AppearanceSettingsView: View {
    @AppStorage(AccentColorStore.storageKey)
    private var selectedHex = AccentColorStore.defaultHex

    private let presets: [(String, String)] = [
        ("Синий", "#0A84FF"),
        ("Фиолетовый", "#8B5CF6"),
        ("Розовый", "#FF375F"),
        ("Красный", "#FF453A"),
        ("Оранжевый", "#FF9F0A"),
        ("Жёлтый", "#FFD60A"),
        ("Зелёный", "#30D158"),
        ("Бирюзовый", "#40C8E0"),
        ("Белый", "#FFFFFF")
    ]

    private var selectedColor: Color {
        AccentColorStore.color(from: selectedHex)
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    selectedColor.opacity(0.75),
                                    selectedColor
                                ]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 54, height: 54)
                        .overlay {
                            Image(systemName: "paintpalette.fill")
                                .font(.title2)
                                .foregroundColor(.white)
                        }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Акцентный цвет")
                            .font(.headline)

                        Text(selectedHex.uppercased())
                            .font(.caption.monospaced())
                            .foregroundColor(.secondary)
                    }

                    Spacer()
                }
                .padding(.vertical, 6)
            }

            Section("Предустановленные цвета") {
                LazyVGrid(
                    columns: [
                        GridItem(.adaptive(minimum: 65))
                    ],
                    spacing: 18
                ) {
                    ForEach(presets, id: \.1) { preset in
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selectedHex = preset.1
                            }
                        } label: {
                            VStack(spacing: 7) {
                                Circle()
                                    .fill(AccentColorStore.color(from: preset.1))
                                    .frame(width: 42, height: 42)
                                    .overlay {
                                        if selectedHex.uppercased() == preset.1 {
                                            Image(systemName: "checkmark")
                                                .font(.headline.bold())
                                                .foregroundColor(
                                                    preset.1 == "#FFFFFF"
                                                        ? .black
                                                        : .white
                                                )
                                        }
                                    }
                                    .overlay {
                                        Circle()
                                            .stroke(
                                                Color.primary.opacity(0.15),
                                                lineWidth: 1
                                            )
                                    }

                                Text(preset.0)
                                    .font(.caption)
                                    .foregroundColor(.primary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 8)
            }

            Section("Свой цвет") {
                ColorPicker(
                    "Выбрать цвет",
                    selection: Binding(
                        get: { selectedColor },
                        set: { newColor in
                            selectedHex = AccentColorStore.hex(from: newColor)
                        }
                    ),
                    supportsOpacity: false
                )

                Button(role: .destructive) {
                    selectedHex = AccentColorStore.defaultHex
                } label: {
                    Label(
                        "Сбросить цвет",
                        systemImage: "arrow.counterclockwise"
                    )
                }
            }

            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Предпросмотр")
                        .font(.headline)

                    Button {} label: {
                        Label("Пример кнопки", systemImage: "checkmark.circle.fill")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(
                                selectedColor,
                                in: RoundedRectangle(cornerRadius: 13)
                            )
                    }
                    .buttonStyle(.plain)

                    Toggle("Пример переключателя", isOn: .constant(true))
                        .tint(selectedColor)
                }
                .padding(.vertical, 6)
            }
        }
        .navigationTitle("Внешний вид")
        .navigationBarTitleDisplayMode(.inline)
        .tint(selectedColor)
    }
}

// MARK: - Changelog

private struct ChangelogEntry: Identifiable {
    let id = UUID()
    let version: String
    let date: String
    let title: String
    let changes: [String]
}

struct ChangelogView: View {
    private let entries: [ChangelogEntry] = [
        ChangelogEntry(
            version: "1.2",
            date: "Текущая версия",
            title: "Swiss Knife REMAKE",
            changes: [
                "Добавлена настройка собственного акцентного цвета.",
                "Добавлено сохранение выбранного цвета.",
                "Добавлен экран истории изменений."
            ]
        )
    ]

    var body: some View {
        List {
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("История изменений")
                            .font(.title2.bold())

                        Text("Развитие Swiss Knife")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 30))
                        .foregroundColor(.accentColor)
                }
                .padding(.vertical, 8)
            }

            ForEach(entries) { entry in
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Версия \(entry.version)")
                                .font(.headline)

                            Spacer()

                            Text(entry.date)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Text(entry.title)
                            .font(.subheadline.weight(.semibold))

                        ForEach(entry.changes, id: \.self) { change in
                            HStack(alignment: .top, spacing: 9) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.accentColor)

                                Text(change)
                                    .font(.subheadline)
                                    .fixedSize(
                                        horizontal: false,
                                        vertical: true
                                    )
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
        }
        .navigationTitle("Changelog")
        .navigationBarTitleDisplayMode(.inline)
    }
}
