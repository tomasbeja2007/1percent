import Foundation
import Observation
import StoreKit

/// StoreKit 2 subscriptions for 1%: loads the yearly and monthly plans, buys,
/// restores, and keeps `isSubscribed` current from verified transactions.
///
/// For local testing, select `Config/OnePercent.storekit` in the scheme
/// (Run → Options → StoreKit Configuration). For release, create the same
/// product IDs in App Store Connect.
@MainActor
@Observable
final class PurchaseManager {
    static let yearlyID = "com.onepercent.app.yearly"
    static let monthlyID = "com.onepercent.app.monthly"
    static let productIDs = [yearlyID, monthlyID]

    enum LoadState: Equatable {
        case idle, loading, loaded, failed
    }

    enum Outcome: Equatable {
        case purchased(trialDays: Int?)
        case cancelled
        case pending
        case failed
    }

    private(set) var products: [Product] = []
    private(set) var loadState: LoadState = .idle
    private(set) var isSubscribed = false
    private(set) var isWorking = false
    private(set) var trialEligibleIDs: Set<String> = []

    @ObservationIgnored private var updates: Task<Void, Never>?

    init() {
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                }
                await self?.refreshEntitlements()
            }
        }
    }

    var yearly: Product? { products.first { $0.id == Self.yearlyID } }
    var monthly: Product? { products.first { $0.id == Self.monthlyID } }

    func load() async {
        guard loadState != .loading else { return }
        loadState = .loading
        do {
            let loaded = try await Product.products(for: Self.productIDs)
            products = loaded.sorted { $0.price > $1.price }
            var eligible: Set<String> = []
            for product in loaded {
                if let subscription = product.subscription,
                   subscription.introductoryOffer != nil,
                   await subscription.isEligibleForIntroOffer {
                    eligible.insert(product.id)
                }
            }
            trialEligibleIDs = eligible
            loadState = loaded.isEmpty ? .failed : .loaded
        } catch {
            loadState = .failed
        }
        await refreshEntitlements()
    }

    /// Length of the free trial in days, when this user can still get one.
    func trialDays(for product: Product) -> Int? {
        guard trialEligibleIDs.contains(product.id),
              let offer = product.subscription?.introductoryOffer,
              offer.paymentMode == .freeTrial else { return nil }
        let period = offer.period
        switch period.unit {
        case .day: return period.value
        case .week: return period.value * 7
        case .month: return period.value * 30
        case .year: return period.value * 365
        @unknown default: return nil
        }
    }

    func purchase(_ product: Product) async -> Outcome {
        isWorking = true
        defer { isWorking = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                guard case .verified(let transaction) = verification else { return .failed }
                await transaction.finish()
                await refreshEntitlements()
                return .purchased(trialDays: trialDays(for: product))
            case .userCancelled:
                return .cancelled
            case .pending:
                return .pending
            @unknown default:
                return .failed
            }
        } catch {
            return .failed
        }
    }

    func restore() async -> Bool {
        isWorking = true
        defer { isWorking = false }
        try? await AppStore.sync()
        await refreshEntitlements()
        return isSubscribed
    }

    func refreshEntitlements() async {
        var active = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.revocationDate == nil,
               Self.productIDs.contains(transaction.productID) {
                active = true
            }
        }
        isSubscribed = active
    }
}
