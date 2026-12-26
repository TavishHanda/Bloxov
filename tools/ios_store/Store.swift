// The App Store in the iPhone app: Apple's side (bridge.c is Godot's, scripts/phone_store.gd uses it and lists the texts).
// StoreKit 2. A paid purchase is reported with Apple's signed proof and stays open until the game says "finish", which it
// does once our server has added the gems: Apple hands an open one over again at the next start.

import Foundation
import StoreKit
import UIKit
#if canImport(DeclaredAgeRange)
import DeclaredAgeRange
#endif

final class Store: @unchecked Sendable {
    static let shared = Store()

    private let lock = NSLock()
    private var said: [String] = []
    private var products: [String: Product] = [:]
    private var open: [String: Transaction] = [:]
    private var listening = false

    private func locked<T>(_ work: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return work()
    }

    func nextAnswer() -> String? {
        locked { said.isEmpty ? nil : said.removeFirst() }
    }

    private func say(_ message: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: message), let text = String(data: data, encoding: .utf8) else { return }
        locked { said.append(text) }
    }

    func ask(_ text: String) {
        guard let message = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any] else { return }
        switch message["do"] as? String {
        case "start":
            start(message["products"] as? [String] ?? [])
        case "again":
            Task { await reportOpen() }
        case "buy":
            buy(message["product"] as? String ?? "", for: message["account"] as? String ?? "")
        case "finish":
            let id = message["id"] as? String ?? ""
            if let transaction = locked({ open.removeValue(forKey: id) }) {
                Task { await transaction.finish() }
            }
        case "age":
            askAge()
        default:
            break
        }
    }

    /// The player's age range (scripts/age_check.gd): "13" = 13 or older, "0" = younger, "none" = not shared, or no law that
    /// asks for it where this Apple Account is from. Apple decides that last one.
    private func askAge() {
        Task { @MainActor in
            var age = "none"
            #if canImport(DeclaredAgeRange)
            if #available(iOS 26.2, *), let screen = await self.screen(),
                (try? await AgeRangeService.shared.isEligibleForAgeFeatures) == true,
                case .sharing(let range)? = try? await AgeRangeService.shared.requestAgeRange(ageGates: 13, in: screen) {
                age = (range.lowerBound ?? 0) >= 13 ? "13" : "0"
            }
            #endif
            self.say(["is": "age", "age": age])
        }
    }

    /// The game's view controller (it's there a moment after the app starts).
    @MainActor private func screen() async -> UIViewController? {
        for _ in 0..<50 {
            let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
            if let found = (windows.first(where: \.isKeyWindow) ?? windows.first)?.rootViewController { return found }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        return nil
    }

    /// Asks for the packs and their prices, and listens for purchases from outside this session (once).
    private func start(_ ids: [String]) {
        if locked({ () -> Bool in defer { listening = true }; return !listening }) {
            Task.detached {
                for await result in Transaction.updates { self.report(result) }
            }
        }
        Task {
            guard let found = try? await Product.products(for: ids), !found.isEmpty else {
                self.say(["is": "no_products"])
                return
            }
            self.locked { for product in found { self.products[product.id] = product } }
            self.say(["is": "products", "prices": Dictionary(uniqueKeysWithValues: found.map { ($0.id, $0.displayPrice) })])
        }
    }

    private func reportOpen() async {
        for await result in Transaction.unfinished { report(result) }
    }

    private func report(_ result: VerificationResult<Transaction>) {
        guard case .verified(let transaction) = result else { return }
        let id = String(transaction.id)
        locked { open[id] = transaction }
        say(["is": "paid", "id": id, "proof": result.jwsRepresentation])
    }

    private func buy(_ id: String, for account: String) {
        guard let product = locked({ products[id] }), let account = UUID(uuidString: account) else {
            say(["is": "ended", "why": "unavailable"])
            return
        }
        Task { @MainActor in
            do {
                switch try await product.purchase(options: [.appAccountToken(account)]) {
                case .success(let result):
                    if case .unverified = result { self.say(["is": "ended", "why": "unavailable"]) }
                    self.report(result)
                case .userCancelled:
                    self.say(["is": "ended", "why": "cancelled"])
                case .pending:
                    self.say(["is": "ended", "why": "purchase_pending"])
                @unknown default:
                    self.say(["is": "ended", "why": "unavailable"])
                }
            } catch {
                self.say(["is": "ended", "why": "unavailable"])
            }
        }
    }
}

@_cdecl("bloxov_store_ask")
public func bloxovStoreAsk(_ text: UnsafePointer<CChar>) {
    Store.shared.ask(String(cString: text))
}

@_cdecl("bloxov_store_answer")
public func bloxovStoreAnswer() -> UnsafeMutablePointer<CChar>? {
    Store.shared.nextAnswer().flatMap { strdup($0) }
}
