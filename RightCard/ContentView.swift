//
//  ContentView.swift
//  RightCard
//
//  Created by Vatsal Chandel on 10/27/25.
//

import SwiftUI
import CoreLocation

struct ContentView: View {
    @StateObject private var locationManager = LocationManager()
    @StateObject private var cardManager = CreditCardManager()
    @StateObject private var proximityNotificationManager: ProximityNotificationManager
    @State private var showingCardManagement = false
    @State private var showingProximityStatus = false
    
    init() {
        let locationManager = LocationManager()
        let cardManager = CreditCardManager()
        let proximityManager = ProximityNotificationManager(
            locationManager: locationManager,
            cardManager: cardManager
        )
        
        _locationManager = StateObject(wrappedValue: locationManager)
        _cardManager = StateObject(wrappedValue: cardManager)
        _proximityNotificationManager = StateObject(wrappedValue: proximityManager)
    }
    
    // Helper function for refresh with haptic feedback
    private func performRefresh() {
        // Haptic feedback
        let impactFeedback = UIImpactFeedbackGenerator(style: .medium)
        impactFeedback.impactOccurred()
        
        Task {
            await locationManager.refreshNearbyBusinesses()
        }
    }
    
    private func showProximityStatus() {
        showingProximityStatus = true
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                // Header
                VStack(spacing: 8) {
                    Image(systemName: "creditcard.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(.blue)
                    
                    Text("RightCard")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    
                    Text("Find the best credit card for your location. Get notified when you're near businesses for 5+ minutes.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top)
                
                // Notification Info Banner
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "bell.badge")
                            .foregroundStyle(.blue)
                        Text("Smart Notifications")
                            .font(.headline)
                            .foregroundStyle(.primary)
                    }
                    
                    Text("When you stay within 20 feet of a business for 5 minutes, you'll get a notification suggesting your best credit card to use.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding()
                .background(Color.blue.opacity(0.1))
                .cornerRadius(12)
                .padding(.horizontal)
                
                // Location Status
                locationStatusView
                    .onAppear {
                        // Start proximity monitoring
                        proximityNotificationManager.startMonitoring()
                        
                        // Debug print user's location when it becomes available
                        if let userLocation = locationManager.currentLocation {
                            print("👤 User Location: \(userLocation.coordinate.latitude), \(userLocation.coordinate.longitude)")
                            Task {
                                await printUserAddress(for: userLocation)
                            }
                        }
                    }
                    .onChange(of: locationManager.currentLocation) { _, newLocation in
                        if let location = newLocation {
                            print("👤 User Location Updated: \(location.coordinate.latitude), \(location.coordinate.longitude)")
                            let accuracyInFeet = location.horizontalAccuracy * 3.28084
                            print("📍 Accuracy: \(Int(accuracyInFeet))ft")
                            Task {
                                await printUserAddress(for: location)
                            }
                        }
                    }
                
                // Nearby Businesses and Recommendations
                if !locationManager.nearbyBusinesses.isEmpty {
                    recommendationsView
                } else if locationManager.isSearchingForBusinesses {
                    ProgressView("Finding nearby businesses...")
                        .padding()
                } else if locationManager.currentLocation != nil {
                    VStack(spacing: 16) {
                        ContentUnavailableView(
                            "No businesses found nearby",
                            systemImage: "location.slash",
                            description: Text("Try moving closer to a store or restaurant")
                        )
                        
                        Button {
                            performRefresh()
                        } label: {
                            HStack {
                                Image(systemName: "arrow.clockwise")
                                Text("Search Again")
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(Color.blue)
                            .foregroundColor(.white)
                            .cornerRadius(8)
                        }
                        .disabled(locationManager.isSearchingForBusinesses)
                    }
                }
                
                Spacer()
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        performRefresh()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.clockwise")
                            Text("Refresh")
                        }
                    }
                    .disabled(locationManager.isSearchingForBusinesses || locationManager.currentLocation == nil)
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu("Options") {
                        Button("Cards") {
                            showingCardManagement = true
                        }
                        
                        Button("Proximity Status") {
                            showProximityStatus()
                        }
                    } primaryAction: {
                        showingCardManagement = true
                    }
                }
            }
            .sheet(isPresented: $showingCardManagement) {
                CardManagementView(cardManager: cardManager)
            }
            .sheet(isPresented: $showingProximityStatus) {
                ProximityStatusView(proximityManager: proximityNotificationManager)
            }
            .alert("Error", isPresented: .constant(locationManager.errorMessage != nil)) {
                Button("OK") {
                    locationManager.errorMessage = nil
                }
            } message: {
                if let errorMessage = locationManager.errorMessage {
                    Text(errorMessage)
                }
            }
        }
    }
    
    private var locationStatusView: some View {
        VStack(spacing: 12) {
            switch locationManager.authorizationStatus {
            case .notDetermined:
                Button("Enable Location Services") {
                    locationManager.requestLocationPermission()
                }
                .buttonStyle(.borderedProminent)
                
            case .denied, .restricted:
                VStack(spacing: 8) {
                    Image(systemName: "location.slash")
                        .font(.system(size: 30))
                        .foregroundStyle(.red)
                    Text("Location access required")
                        .font(.headline)
                    Text("Please enable location services in Settings to get card recommendations")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                
            case .authorizedWhenInUse, .authorizedAlways:
                HStack {
                    Image(systemName: "location.fill")
                        .foregroundStyle(.green)
                    Text("Location services active")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    
                    Spacer()
                    
                    HStack(spacing: 4) {
                        Image(systemName: proximityNotificationManager.notificationPermissionGranted ? "bell.fill" : "bell.slash")
                            .font(.caption2)
                            .foregroundStyle(proximityNotificationManager.notificationPermissionGranted ? .blue : .orange)
                        Text(proximityNotificationManager.notificationPermissionGranted ? "Notifications on" : "Notifications off")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                
            @unknown default:
                EmptyView()
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
        .padding(.horizontal)
    }
    
    private var recommendationsView: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Nearby Businesses")
                    .font(.headline)
                
                Spacer()
                
                Button {
                    performRefresh()
                } label: {
                    HStack(spacing: 4) {
                        if locationManager.isSearchingForBusinesses {
                            ProgressView()
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text(locationManager.isSearchingForBusinesses ? "Searching..." : "Refresh")
                    }
                    .font(.subheadline)
                }
                .disabled(locationManager.isSearchingForBusinesses || locationManager.currentLocation == nil)
            }
            .padding(.horizontal)
            
            ForEach(locationManager.nearbyBusinesses.prefix(3)) { business in
                BusinessCardView(
                    business: business,
                    recommendation: cardManager.getBestCardRecommendation(
                        for: business.category,
                        businessName: business.name
                    ),
                    allRecommendations: cardManager.getAllRecommendations(
                        for: business.category,
                        businessName: business.name
                    )
                )
                .onAppear {
                    // Debug prints for business information
                    print("🏪 Business: \(business.name)")
                    print("📍 Coordinates: \(business.coordinate.latitude), \(business.coordinate.longitude)")
                    print("📏 Distance: \(Int(business.distance))ft away")
                    print("🏷️ Category: \(business.category.displayName)")
                    
                    // Get address for this business location
                    Task {
                        await printBusinessAddress(for: business)
                    }
                    
                    print("---")
                }
            }
        }
    }
    
    // MARK: - Debug Helper Functions
    private func printBusinessAddress(for business: BusinessLocation) async {
        let location = CLLocation(latitude: business.coordinate.latitude, longitude: business.coordinate.longitude)
        let geocoder = CLGeocoder()
        
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            if let placemark = placemarks.first {
                let address = formatAddress(from: placemark)
                print("🏠 \(business.name) Address: \(address)")
                
                // Also print user's distance from this location if we have user location
                if let userLocation = locationManager.currentLocation {
                    let actualDistance = userLocation.distance(from: location)
                    let actualDistanceInFeet = actualDistance * 3.28084
                    print("📍 Actual distance from user: \(Int(actualDistanceInFeet))ft")
                }
            }
        } catch {
            print("❌ Failed to get address for \(business.name): \(error.localizedDescription)")
        }
    }
    
    private func printUserAddress(for location: CLLocation) async {
        let geocoder = CLGeocoder()
        
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            if let placemark = placemarks.first {
                let address = formatAddress(from: placemark)
                print("🏠 User Address: \(address)")
            }
        } catch {
            print("❌ Failed to get user address: \(error.localizedDescription)")
        }
    }
    
    private func formatAddress(from placemark: CLPlacemark) -> String {
        var addressComponents: [String] = []
        
        if let streetNumber = placemark.subThoroughfare {
            addressComponents.append(streetNumber)
        }
        if let streetName = placemark.thoroughfare {
            addressComponents.append(streetName)
        }
        if let city = placemark.locality {
            addressComponents.append(city)
        }
        if let state = placemark.administrativeArea {
            addressComponents.append(state)
        }
        if let zipCode = placemark.postalCode {
            addressComponents.append(zipCode)
        }
        
        return addressComponents.joined(separator: ", ")
    }
}

struct BusinessCardView: View {
    let business: BusinessLocation
    let recommendation: CardRecommendation?
    let allRecommendations: [CardRecommendation]
    @State private var showingAllRecommendations = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Business Info
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(business.name)
                        .font(.headline)
                        .lineLimit(1)
                    
                    HStack {
                        Image(systemName: business.category.icon)
                            .font(.caption)
                        Text(business.category.displayName)
                            .font(.caption)
                        
                        Spacer()
                        
                        Text("\(Int(business.distance))ft away")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                
                Spacer()
                
                Button("All Cards") {
                    showingAllRecommendations = true
                }
                .font(.caption)
            }
            
            // Best Card Recommendation
            if let recommendation = recommendation {
                RecommendationCardView(recommendation: recommendation, isTopChoice: true)
            } else {
                Text("No credit cards added")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(radius: 2)
        .padding(.horizontal)
        .sheet(isPresented: $showingAllRecommendations) {
            AllRecommendationsView(
                business: business,
                recommendations: allRecommendations
            )
        }
    }
}

struct RecommendationCardView: View {
    let recommendation: CardRecommendation
    let isTopChoice: Bool
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(recommendation.card.name)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text("•••• \(recommendation.card.lastFourDigits)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                Text(recommendation.rewardDescription)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(isTopChoice ? .green : .primary)
                
                if isTopChoice {
                    Text("BEST CHOICE")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundStyle(.green)
                }
            }
        }
        .padding()
        .background(isTopChoice ? Color.green.opacity(0.1) : Color(.systemGray6))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isTopChoice ? Color.green : Color.clear, lineWidth: 1)
        )
    }
}



struct ProximityStatusView: View {
    @ObservedObject var proximityManager: ProximityNotificationManager
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("This view shows which businesses you are currently near and how long you've been within 20 feet of them. You'll receive a notification to use your best card after being near a business for 5 minutes.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                let proximityStates = proximityManager.getProximityStates()
                
                if proximityStates.isEmpty {
                    Section("Proximity Status") {
                        Text("No businesses being monitored")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Section("Currently Monitoring") {
                        ForEach(proximityStates, id: \.businessId) { state in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(state.businessName)
                                        .font(.headline)
                                    Spacer()
                                    Circle()
                                        .fill(state.isWithinProximity ? .green : .gray)
                                        .frame(width: 12, height: 12)
                                }
                                
                                HStack {
                                    Text(state.isWithinProximity ? "Within 20ft" : "Not in proximity")
                                        .font(.caption)
                                        .foregroundStyle(state.isWithinProximity ? .green : .secondary)
                                    
                                    Spacer()
                                    
                                    if state.isWithinProximity {
                                        Text("Time: \(state.dwellTimeString)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                
                                if state.notificationSent {
                                    Text("✅ Notification sent")
                                        .font(.caption2)
                                        .foregroundStyle(.green)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .navigationTitle("Proximity Monitor")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

#Preview {
    ContentView()
}
