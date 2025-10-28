//
//  CreditCardManager.swift
//  RightCard
//
//  Created by Vatsal Chandel on 10/27/25.
//

import Foundation
import Combine

@MainActor
class CreditCardManager: ObservableObject {
    @Published var creditCards: [CreditCard] = []
    
    private let userDefaults = UserDefaults.standard
    private let cardsKey = "savedCreditCards"
    
    init() {
        loadCards()
        
        // Add some sample cards if none exist (for demo purposes)
        if creditCards.isEmpty {
            addSampleCards()
        }
    }
    
    func addCard(_ card: CreditCard) {
        creditCards.append(card)
        saveCards()
    }
    
    func removeCard(at index: Int) {
        creditCards.remove(at: index)
        saveCards()
    }
    
    func updateCard(_ card: CreditCard) {
        if let index = creditCards.firstIndex(where: { $0.id == card.id }) {
            creditCards[index] = card
            saveCards()
        }
    }
    
    func getBestCardRecommendation(for category: MerchantCategory, businessName: String?) -> CardRecommendation? {
        guard !creditCards.isEmpty else { return nil }
        
        let bestCard = creditCards.max { card1, card2 in
            card1.rewardRate(for: category) < card2.rewardRate(for: category)
        }
        
        guard let card = bestCard else { return nil }
        
        return CardRecommendation(
            card: card,
            rewardRate: card.rewardRate(for: category),
            category: category,
            businessName: businessName
        )
    }
    
    func getAllRecommendations(for category: MerchantCategory, businessName: String?) -> [CardRecommendation] {
        return creditCards.map { card in
            CardRecommendation(
                card: card,
                rewardRate: card.rewardRate(for: category),
                category: category,
                businessName: businessName
            )
        }.sorted { $0.rewardRate > $1.rewardRate }
    }
    
    private func loadCards() {
        if let data = userDefaults.data(forKey: cardsKey),
           let cards = try? JSONDecoder().decode([CreditCard].self, from: data) {
            creditCards = cards
        }
    }
    
    private func saveCards() {
        if let data = try? JSONEncoder().encode(creditCards) {
            userDefaults.set(data, forKey: cardsKey)
        }
    }
    
    private func addSampleCards() {
        // Sample cards with realistic reward structures
        let appleCard = CreditCard(
            name: "Apple Card",
            issuer: "Goldman Sachs",
            lastFourDigits: "1234",
            rewards: [:],
            defaultRewardRate: 2
        )
        
        let biltCard = CreditCard(
            name: "Bilt Mastercard",
            issuer: "Wells Fargo",
            lastFourDigits: "1234",
            rewards: [
                .travel: 2.0,
                .restaurant: 3.0,
            ],
            defaultRewardRate: 1.0
        )
        
        let amazonPrimeVisa = CreditCard(
            name: "Amazon Prime Visa",
            issuer: "Chase",
            lastFourDigits: "1234",
            rewards: [
                .wholeFoods: 5.0,
                .restaurant: 2.0,
            ],
            defaultRewardRate: 1.0
        )
        
        creditCards = [appleCard, biltCard, amazonPrimeVisa]
        saveCards()
    }
}
