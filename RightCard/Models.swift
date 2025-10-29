//
//  Models.swift
//  RightCard
//
//  Created by Vatsal Chandel on 10/27/25.
//

import Foundation
import CoreLocation
import Combine

// MARK: - Merchant Categories
enum MerchantCategory: String, CaseIterable, Identifiable, Codable {
    case grocery = "grocery"
    case wholeFoods = "whole_foods"
    case gasStation = "gas_station"
    case restaurant = "restaurant"
    case retail = "retail"
    case pharmacy = "pharmacy"
    case travel = "travel"
    case entertainment = "entertainment"
    case hotel = "hotel"
    case other = "other"
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .grocery: return "Grocery Stores"
        case .wholeFoods: return "Whole Foods"
        case .gasStation: return "Gas Stations"
        case .restaurant: return "Restaurants"
        case .retail: return "Retail"
        case .pharmacy: return "Pharmacy"
        case .travel: return "Travel"
        case .entertainment: return "Entertainment"
        case .hotel: return "Hotels"
        case .other: return "Other"
        }
    }
    
    var icon: String {
        switch self {
        case .grocery: return "cart.fill"
        case .wholeFoods: return "leaf.fill"
        case .gasStation: return "fuelpump.fill"
        case .restaurant: return "fork.knife"
        case .retail: return "bag.fill"
        case .pharmacy: return "cross.fill"
        case .travel: return "airplane"
        case .entertainment: return "tv.fill"
        case .hotel: return "bed.double.fill"
        case .other: return "building.2.fill"
        }
    }
}

// MARK: - Credit Card Model
struct CreditCard: Identifiable, Codable {
    let id: UUID
    var name: String
    var issuer: String
    var lastFourDigits: String
    var rewards: [MerchantCategory: Double] // Category to cashback percentage
    var defaultRewardRate: Double // Default rate for categories not specified
    
    init(name: String, issuer: String, lastFourDigits: String, rewards: [MerchantCategory: Double] = [:], defaultRewardRate: Double = 1.0) {
        self.id = UUID()
        self.name = name
        self.issuer = issuer
        self.lastFourDigits = lastFourDigits
        self.rewards = rewards
        self.defaultRewardRate = defaultRewardRate
    }
    
    init(id: UUID, name: String, issuer: String, lastFourDigits: String, rewards: [MerchantCategory: Double] = [:], defaultRewardRate: Double = 1.0) {
        self.id = id
        self.name = name
        self.issuer = issuer
        self.lastFourDigits = lastFourDigits
        self.rewards = rewards
        self.defaultRewardRate = defaultRewardRate
    }
    
    func rewardRate(for category: MerchantCategory) -> Double {
        return rewards[category] ?? defaultRewardRate
    }
}

// MARK: - Location Business Information
struct BusinessLocation: Identifiable {
    let id = UUID()
    let name: String
    let category: MerchantCategory
    let coordinate: CLLocationCoordinate2D
    let distance: Double // in feet
}

// MARK: - Card Recommendation
struct CardRecommendation: Identifiable {
    let id = UUID()
    let card: CreditCard
    let rewardRate: Double
    let category: MerchantCategory
    let businessName: String?
    
    var rewardDescription: String {
        if rewardRate == 1.0 {
            return "1x points (default rate)"
        } else {
            return "\(String(format: "%.1f", rewardRate))% cashback"
        }
    }
}
