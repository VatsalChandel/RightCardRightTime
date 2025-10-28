//
//  ProximityNotificationManager.swift
//  RightCard
//
//  Created by Vatsal Chandel on 10/28/25.
//

import Foundation
import CoreLocation
import UserNotifications
import Combine

@MainActor
class ProximityNotificationManager: NSObject, ObservableObject {
    private let locationManager: LocationManager
    private let cardManager: CreditCardManager
    
    // Published state for UI
    @Published var notificationPermissionGranted = false
    
    // Tracking state for each business location
    private var businessProximityState: [UUID: ProximityState] = [:]
    private var cancellables = Set<AnyCancellable>()
    
    // Configuration
    private let proximityThresholdFeet: Double = 20.0
    private let dwellTimeThresholdMinutes: TimeInterval = 5.0 * 60.0 // 5 minutes in seconds
    
    // Timer for checking dwell time
    private var dwellTimer: Timer?
    
    init(locationManager: LocationManager, cardManager: CreditCardManager) {
        self.locationManager = locationManager
        self.cardManager = cardManager
        super.init()
        
        setupLocationObservers()
        requestNotificationPermission()
    }
    
    private func setupLocationObservers() {
        // Observe location updates
        locationManager.$currentLocation
            .compactMap { $0 }
            .sink { [weak self] location in
                self?.handleLocationUpdate(location)
            }
            .store(in: &cancellables)
        
        // Observe nearby businesses updates
        locationManager.$nearbyBusinesses
            .sink { [weak self] businesses in
                self?.handleBusinessesUpdate(businesses)
            }
            .store(in: &cancellables)
    }
    
    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                switch settings.authorizationStatus {
                case .notDetermined:
                    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
                        DispatchQueue.main.async {
                            self?.notificationPermissionGranted = granted
                            if let error = error {
                                print("❌ Notification permission error: \(error)")
                            } else {
                                print("📱 Notification permission granted: \(granted)")
                            }
                        }
                    }
                case .denied:
                    self?.notificationPermissionGranted = false
                    print("⚠️ Notifications denied - users won't receive card recommendations")
                case .authorized, .provisional, .ephemeral:
                    self?.notificationPermissionGranted = true
                    print("✅ Notifications already authorized")
                @unknown default:
                    self?.notificationPermissionGranted = false
                    print("⚠️ Unknown notification authorization status")
                }
            }
        }
    }
    
    private func handleLocationUpdate(_ location: CLLocation) {
        updateProximityStates(for: location)
    }
    
    private func handleBusinessesUpdate(_ businesses: [BusinessLocation]) {
        // Remove proximity states for businesses that are no longer nearby
        let currentBusinessIds = Set(businesses.map { $0.id })
        let stateBusinessIds = Set(businessProximityState.keys)
        
        for businessId in stateBusinessIds {
            if !currentBusinessIds.contains(businessId) {
                businessProximityState.removeValue(forKey: businessId)
                print("🗑️ Removed proximity state for business: \(businessId)")
            }
        }
    }
    
    private func updateProximityStates(for currentLocation: CLLocation) {
        let currentTime = Date()
        
        for business in locationManager.nearbyBusinesses {
            let businessLocation = CLLocation(
                latitude: business.coordinate.latitude,
                longitude: business.coordinate.longitude
            )
            
            let distanceInMeters = currentLocation.distance(from: businessLocation)
            let distanceInFeet = distanceInMeters * 3.28084 // Convert to feet
            
            let isWithinProximity = distanceInFeet <= proximityThresholdFeet
            
            if var proximityState = businessProximityState[business.id] {
                // Update existing state
                if isWithinProximity {
                    if !proximityState.isWithinProximity {
                        // Just entered proximity
                        proximityState.isWithinProximity = true
                        proximityState.enteredProximityTime = currentTime
                        proximityState.notificationSent = false
                        print("📍 Entered proximity of \(business.name)")
                    }
                    
                    // Check if we've been within proximity long enough to send notification
                    if !proximityState.notificationSent,
                       let enteredTime = proximityState.enteredProximityTime,
                       currentTime.timeIntervalSince(enteredTime) >= dwellTimeThresholdMinutes {
                        
                        sendCardRecommendationNotification(for: business)
                        proximityState.notificationSent = true
                        print("📱 Sent notification for \(business.name) after \(dwellTimeThresholdMinutes/60) minutes")
                    }
                } else {
                    if proximityState.isWithinProximity {
                        // Just left proximity
                        proximityState.isWithinProximity = false
                        proximityState.enteredProximityTime = nil
                        proximityState.notificationSent = false
                        print("🚪 Left proximity of \(business.name)")
                    }
                }
                
                businessProximityState[business.id] = proximityState
            } else {
                // Create new state
                let newState = ProximityState(
                    businessId: business.id,
                    businessName: business.name,
                    isWithinProximity: isWithinProximity,
                    enteredProximityTime: isWithinProximity ? currentTime : nil,
                    notificationSent: false
                )
                businessProximityState[business.id] = newState
                
                if isWithinProximity {
                    print("📍 Started tracking proximity for \(business.name)")
                }
            }
        }
    }
    
    private func sendCardRecommendationNotification(for business: BusinessLocation) {
        guard let recommendation = cardManager.getBestCardRecommendation(
            for: business.category,
            businessName: business.name
        ) else {
            print("❌ No card recommendation available for \(business.name)")
            return
        }
        
        let content = UNMutableNotificationContent()
        content.title = "Best Card Recommendation"
        content.body = "Use your \(recommendation.card.name) at \(business.name) for \(recommendation.rewardDescription)"
        content.sound = .default
        
        // Add custom data for potential future use
        content.userInfo = [
            "businessId": business.id.uuidString,
            "businessName": business.name,
            "cardId": recommendation.card.id.uuidString,
            "cardName": recommendation.card.name,
            "rewardRate": recommendation.rewardRate,
            "category": business.category.rawValue
        ]
        
        // Create a unique identifier for this notification
        let identifier = "card_recommendation_\(business.id.uuidString)"
        
        let request = UNNotificationRequest(
            identifier: identifier,
            content: content,
            trigger: nil // Send immediately
        )
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("❌ Failed to send notification: \(error)")
            } else {
                print("📱 Successfully sent notification for \(business.name)")
            }
        }
    }
    
    // MARK: - Public Methods
    
    func startMonitoring() {
        print("🔄 Started proximity monitoring")
        // Check notification permissions when starting
        requestNotificationPermission()
        // Monitoring starts automatically when location updates begin
    }
    
    func stopMonitoring() {
        print("⏹️ Stopped proximity monitoring")
        businessProximityState.removeAll()
        dwellTimer?.invalidate()
        dwellTimer = nil
    }
    
    // MARK: - Debug Methods
    
    func getProximityStates() -> [ProximityState] {
        return Array(businessProximityState.values)
    }
}

// MARK: - Proximity State Model

struct ProximityState: Identifiable {
    var id: UUID { businessId }
    let businessId: UUID
    let businessName: String
    var isWithinProximity: Bool
    var enteredProximityTime: Date?
    var notificationSent: Bool
    
    var dwellTime: TimeInterval? {
        guard let enteredTime = enteredProximityTime else { return nil }
        return Date().timeIntervalSince(enteredTime)
    }
    
    var dwellTimeString: String {
        guard let dwellTime = dwellTime else { return "Not in proximity" }
        let minutes = Int(dwellTime / 60)
        let seconds = Int(dwellTime.truncatingRemainder(dividingBy: 60))
        return "\(minutes)m \(seconds)s"
    }
}