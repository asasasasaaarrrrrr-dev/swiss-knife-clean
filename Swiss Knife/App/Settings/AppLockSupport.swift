
import SwiftUI
import UIKit
import Combine
import LocalAuthentication
import Security

// MARK: - App Lock Manager

final class AppLockManager: ObservableObject {

    static let shared = AppLockManager()

    @Published var isLocked: Bool
    @Published var isEnabled: Bool
    @Published var isBiometricEnabled: Bool

    private let enabledKey = "swissKnifeAppLockEnabled"
    private let biometricKey = "swissKnifeAppLockBiometricEnabled"

    private let keychainService = "com.montex.swissknife.applock"
    private let keychainAccount = "app-pin"

    private var hasInitialized = false

    private init() {
        let defaults = UserDefaults.standard
        let enabled = defaults.bool(forKey: enabledKey)

        self.isEnabled = enabled
        self.isBiometricEnabled = defaults.bool(forKey: biometricKey)
        self.isLocked = enabled
    }

    // MARK: - Launch / Background

    func lockForLaunchIfNeeded() {
        guard !hasInitialized else { return }

        hasInitialized = true
        isEnabled = UserDefaults.standard.bool(forKey: enabledKey)
        isLocked = isEnabled
    }

    func lockForBackgroundIfNeeded() {
        guard isEnabled else { return }
        isLocked = true
    }

    // MARK: - PIN

    var hasSavedPIN: Bool {
        getPIN() != nil
    }

    @discardableResult
    func setPIN(_ pin: String) -> Bool {
        guard pin.count == 6,
              pin.allSatisfy({ $0 >= "0" && $0 <= "9" }),
              let data = pin.data(using: .utf8) else {
            return false
        }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount
        ]

        let updateAttributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String:
                kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(
            query as CFDictionary,
            updateAttributes as CFDictionary
        )

        if updateStatus == errSecSuccess {
            return true
        }

        guard updateStatus == errSecItemNotFound else {
            return false
        }

        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] =
            kSecAttrAccessibleWhenUnlockedThisDeviceOnly

        return SecItemAdd(
            addQuery as CFDictionary,
            nil
        ) == errSecSuccess
    }

    func verifyPIN(_ pin: String) -> Bool {
        guard pin.count == 6,
              pin.allSatisfy({ $0 >= "0" && $0 <= "9" }),
              let savedPIN = getPIN() else {
            return false
        }

        return savedPIN == pin
    }

    func removePIN() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount
        ]

        SecItemDelete(query as CFDictionary)
    }

    private func getPIN() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: CFTypeRef?

        let status = SecItemCopyMatching(
            query as CFDictionary,
            &result
        )

        guard status == errSecSuccess,
              let data = result as? Data else {
            return nil
        }

        return String(data: data, encoding: .utf8)
    }

    // MARK: - Enable / Disable

    func setEnabled(_ enabled: Bool) {
        if enabled && !hasSavedPIN {
            return
        }

        isEnabled = enabled

        UserDefaults.standard.set(
            enabled,
            forKey: enabledKey
        )

        isLocked = enabled
    }

    // MARK: - Biometrics

    var canUseBiometrics: Bool {
        let context = LAContext()
        var error: NSError?

        return context.canEvaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            error: &error
        )
    }

    var biometricName: String {
        let context = LAContext()
        var error: NSError?

        _ = context.canEvaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            error: &error
        )

        switch context.biometryType {
        case .faceID:
            return "Face ID"
        case .touchID:
            return "Touch ID"
        default:
            return "Биометрия"
        }
    }

    var biometricSymbol: String {
        let context = LAContext()
        var error: NSError?

        _ = context.canEvaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            error: &error
        )

        switch context.biometryType {
        case .faceID:
            return "faceid"
        case .touchID:
            return "touchid"
        default:
            return "lock.fill"
        }
    }

    func setBiometricEnabled(_ enabled: Bool) {
        isBiometricEnabled = enabled

        UserDefaults.standard.set(
            enabled,
            forKey: biometricKey
        )
    }

    func authenticateWithBiometrics(
        completion: @escaping (Bool) -> Void
    ) {
        let context = LAContext()
        context.localizedCancelTitle = "Ввести PIN"

        var error: NSError?

        guard context.canEvaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            error: &error
        ) else {
            completion(false)
            return
        }

        context.evaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            localizedReason: "Разблокировать Swiss Knife"
        ) { success, _ in
            DispatchQueue.main.async {
                completion(success)
            }
        }
    }

    func unlock() {
        isLocked = false
    }
}

// MARK: - App Lock View

struct AppLockView: View {

    @ObservedObject var manager: AppLockManager

    @State private var enteredPIN = ""
    @State private var errorMessage = ""
    @State private var isAuthenticating = false

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: 18),
        count: 3
    )

    var body: some View {
        ZStack {
            Color(
                red: 0.025,
                green: 0.03,
                blue: 0.045
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {

                Spacer()

                Image(systemName: "lock.fill")
                    .font(.system(size: 38, weight: .medium))
                    .foregroundColor(.white)

                Text("Swiss Knife")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.top, 18)

                Text("Введите PIN-код")
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.55))
                    .padding(.top, 8)

                HStack(spacing: 18) {
                    ForEach(0..<6, id: \.self) { index in
                        Circle()
                            .fill(
                                index < enteredPIN.count
                                ? Color.blue
                                : Color.white.opacity(0.16)
                            )
                            .frame(width: 12, height: 12)
                    }
                }
                .padding(.top, 35)

                Text(errorMessage.isEmpty ? " " : errorMessage)
                    .font(.system(size: 13))
                    .foregroundColor(.red)
                    .padding(.top, 18)

                LazyVGrid(columns: columns, spacing: 15) {
                    ForEach(1...9, id: \.self) { number in
                        numberButton("\(number)")
                    }

                    Color.clear
                        .frame(height: 65)

                    numberButton("0")

                    Button {
                        if !enteredPIN.isEmpty {
                            enteredPIN.removeLast()
                            errorMessage = ""
                        }
                    } label: {
                        Image(systemName: "delete.left")
                            .font(.system(size: 22))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 65)
                            .background(Color.white.opacity(0.08))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 35)
                .padding(.top, 10)

                if manager.isBiometricEnabled &&
                    manager.canUseBiometrics {

                    Button {
                        authenticateBiometrics()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: manager.biometricSymbol)
                                .font(.system(size: 22))

                            Text(
                                "Разблокировать через \(manager.biometricName)"
                            )
                            .font(.system(size: 14, weight: .medium))
                        }
                        .foregroundColor(.blue)
                        .padding(.top, 28)
                    }
                    .buttonStyle(.plain)
                }

                Spacer()
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            if manager.isBiometricEnabled &&
                manager.canUseBiometrics {
                authenticateBiometrics()
            }
        }
    }

    private func numberButton(_ number: String) -> some View {
        Button {
            guard enteredPIN.count < 6 else { return }

            enteredPIN.append(number)
            errorMessage = ""

            if enteredPIN.count == 6 {
                verifyEnteredPIN()
            }
        } label: {
            Text(number)
                .font(.system(size: 25, weight: .medium))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 65)
                .background(Color.white.opacity(0.08))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }

    private func verifyEnteredPIN() {
        if manager.verifyPIN(enteredPIN) {
            manager.unlock()
        } else {
            enteredPIN = ""
            errorMessage = "Неверный PIN-код"
        }
    }

    private func authenticateBiometrics() {
        guard !isAuthenticating else { return }

        isAuthenticating = true

        manager.authenticateWithBiometrics { success in
            isAuthenticating = false

            if success {
                manager.unlock()
            }
        }
    }
}

// MARK: - App Lock Settings

struct AppLockSettingsView: View {

    @ObservedObject private var manager = AppLockManager.shared

    @State private var showingPINSetup = false
    @State private var showingDisableAlert = false

    var body: some View {
        Form {

            Section {
                Toggle(
                    "Защита PIN-кодом",
                    isOn: Binding(
                        get: { manager.isEnabled },
                        set: { enabled in
                            if enabled {
                                if manager.hasSavedPIN {
                                    manager.setEnabled(true)
                                } else {
                                    showingPINSetup = true
                                }
                            } else {
                                showingDisableAlert = true
                            }
                        }
                    )
                )

                if manager.isEnabled {
                    Button("Изменить PIN-код") {
                        showingPINSetup = true
                    }
                }
            } footer: {
                Text(
                    "Swiss Knife будет запрашивать шестизначный PIN-код при запуске и после возвращения из фона."
                )
            }

            Section("Биометрия") {
                Toggle(
                    "Использовать \(manager.biometricName)",
                    isOn: Binding(
                        get: { manager.isBiometricEnabled },
                        set: {
                            manager.setBiometricEnabled($0)
                        }
                    )
                )
                .disabled(
                    !manager.canUseBiometrics ||
                    !manager.isEnabled
                )
            }
        }
        .navigationTitle("Блокировка приложения")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingPINSetup) {
            NavigationView {
                AppLockSetupView()
            }
        }
        .alert(
            "Отключить защиту?",
            isPresented: $showingDisableAlert
        ) {
            Button("Отмена", role: .cancel) {}

            Button("Отключить", role: .destructive) {
                manager.setEnabled(false)
            }
        } message: {
            Text(
                "После отключения PIN-код больше не будет запрашиваться."
            )
        }
    }
}

// MARK: - PIN Setup

struct AppLockSetupView: View {

    @Environment(\.dismiss) private var dismiss

    @ObservedObject private var manager = AppLockManager.shared

    @State private var firstPIN = ""
    @State private var secondPIN = ""
    @State private var confirming = false
    @State private var errorMessage = ""

    private var currentPIN: String {
        confirming ? secondPIN : firstPIN
    }

    var body: some View {
        ZStack {
            Color(
                red: 0.025,
                green: 0.03,
                blue: 0.045
            )
            .ignoresSafeArea()

            VStack(spacing: 25) {

                Spacer()

                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 42))
                    .foregroundColor(.blue)

                Text(
                    confirming
                    ? "Подтвердите PIN"
                    : "Создайте PIN"
                )
                .font(.system(size: 25, weight: .bold))
                .foregroundColor(.white)

                Text(
                    confirming
                    ? "Введите шестизначный код ещё раз"
                    : "Придумайте шестизначный код для Swiss Knife"
                )
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.55))

                HStack(spacing: 18) {
                    ForEach(0..<6, id: \.self) { index in
                        Circle()
                            .fill(
                                index < currentPIN.count
                                ? Color.blue
                                : Color.white.opacity(0.16)
                            )
                            .frame(width: 12, height: 12)
                    }
                }
                .padding(.top, 15)

                Text(errorMessage.isEmpty ? " " : errorMessage)
                    .font(.system(size: 13))
                    .foregroundColor(.red)

                keypad

                Spacer()
            }
            .padding(.horizontal, 25)
        }
        .preferredColorScheme(.dark)
        .navigationTitle("Настройка PIN")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Отмена") {
                    dismiss()
                }
            }
        }
    }

    private var keypad: some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: 18),
            count: 3
        )

        return LazyVGrid(columns: columns, spacing: 15) {
            ForEach(1...9, id: \.self) { number in
                setupNumberButton("\(number)")
            }

            Color.clear
                .frame(height: 65)

            setupNumberButton("0")

            Button {
                if confirming {
                    if !secondPIN.isEmpty {
                        secondPIN.removeLast()
                    }
                } else if !firstPIN.isEmpty {
                    firstPIN.removeLast()
                }

                errorMessage = ""
            } label: {
                Image(systemName: "delete.left")
                    .font(.system(size: 22))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 65)
                    .background(Color.white.opacity(0.08))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
    }

    private func setupNumberButton(_ number: String) -> some View {
        Button {
            guard currentPIN.count < 6 else { return }

            if confirming {
                secondPIN.append(number)
            } else {
                firstPIN.append(number)
            }

            errorMessage = ""

            if currentPIN.count == 6 {
                handleCompletedPIN()
            }
        } label: {
            Text(number)
                .font(.system(size: 25, weight: .medium))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 65)
                .background(Color.white.opacity(0.08))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }

    private func handleCompletedPIN() {
        if !confirming {
            confirming = true
            return
        }

        guard firstPIN == secondPIN else {
            firstPIN = ""
            secondPIN = ""
            confirming = false
            errorMessage = "PIN-коды не совпадают"
            return
        }

        guard manager.setPIN(firstPIN) else {
            firstPIN = ""
            secondPIN = ""
            confirming = false
            errorMessage = "Не удалось сохранить PIN"
            return
        }

        manager.setEnabled(true)
        dismiss()
    }
}
