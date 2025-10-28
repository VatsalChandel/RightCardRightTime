//
//  LocationManager.swift
//  RightCard
//
//  Created by Vatsal Chandel on 10/27/25.
//

import Foundation
import CoreLocation
import MapKit
import Combine

@MainActor
class LocationManager: NSObject, ObservableObject {
    private let locationManager = CLLocationManager()
    
    // MARK: - Distance Configuration (in feet)
    /// Distance threshold for location updates (feet)
    private let locationUpdateDistance: Double = 33        // Update every 33 feet
    
    /// Search radius for finding businesses (feet)
    private let searchRadiusFeet: Double = 500           // Search within 6562 feet radius
    
    /// Maximum distance to include businesses in initial results (feet)
    private let maxBusinessDistance: Double = 500        // Max distance for businesses (6562 feet)
    
    /// Final filter distance for refined results (feet)
    private let finalFilterDistance: Double = 150        // Final filter distance (1640 feet)
    
    /// Conversion factor: meters to feet
    private let metersToFeet: Double = 3.28084
    
    @Published var currentLocation: CLLocation?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var nearbyBusinesses: [BusinessLocation] = []
    @Published var isSearchingForBusinesses = false
    @Published var errorMessage: String?
    
    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.distanceFilter = locationUpdateDistance / metersToFeet // Convert feet to meters for API
    }
    
    func requestLocationPermission() {
        locationManager.requestWhenInUseAuthorization()
    }
    
    func startLocationUpdates() {
        guard authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways else {
            requestLocationPermission()
            return
        }
        locationManager.startUpdatingLocation()
    }
    
    func stopLocationUpdates() {
        locationManager.stopUpdatingLocation()
    }
    
    func refreshNearbyBusinesses() async {
        print("🔄 Manual refresh triggered by user")
        await searchNearbyBusinesses()
    }
    
    func searchNearbyBusinesses() async {
        guard let location = currentLocation else { return }
        
        print("🔍 Starting search for businesses near: \(location.coordinate.latitude), \(location.coordinate.longitude)")
        
        isSearchingForBusinesses = true
        errorMessage = nil
        
        do {
            let businesses = try await findNearbyBusinesses(at: location)
            print("📍 Found \(businesses.count) nearby businesses")
            nearbyBusinesses = businesses
        } catch {
            print("❌ Search failed: \(error.localizedDescription)")
            errorMessage = "Failed to find nearby businesses: \(error.localizedDescription)"
        }
        
        isSearchingForBusinesses = false
    }
    
    private func findNearbyBusinesses(at location: CLLocation) async throws -> [BusinessLocation] {
        // Comprehensive search for all types of businesses
        let searchQueries = [
            // Food & Dining
            "restaurants",
            "fast food",
            "sandwich shops",
            "delis",
            "cafes",
            "coffee shops",
            "bakeries",
            "pizza",
            "food trucks",
            "bars",
            "pubs",
            
            // Retail & Shopping
            "grocery stores",
            "supermarkets",
            "convenience stores",
            "retail stores",
            "department stores",
            "clothing stores",
            "electronics stores",
            "bookstores",
            "gift shops",
            "shopping centers",
            "malls",
            
            // Services
            "gas stations",
            "pharmacies",
            "banks",
            "ATMs",
            "post offices",
            "dry cleaners",
            "hair salons",
            "nail salons",
            "auto repair",
            "car wash",
            
            // Health & Wellness
            "gyms",
            "fitness centers",
            "medical offices",
            "dental offices",
            "urgent care",
            "spas",
            
            // Entertainment & Leisure
            "movie theaters",
            "bowling alleys",
            "arcades",
            "parks",
            "museums",
            
            // Hotels & Lodging
            "hotels",
            "motels",
            
            // General catch-all searches
            "stores",
            "businesses",
            "shops",
            "food",
            "places to eat"
        ]
        
        var allBusinesses: [BusinessLocation] = []
        
        for query in searchQueries {
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query
            
            // Create a smaller, more focused region
            let searchRadiusMeters = searchRadiusFeet / metersToFeet
            request.region = MKCoordinateRegion(
                center: location.coordinate,
                latitudinalMeters: searchRadiusMeters,
                longitudinalMeters: searchRadiusMeters
            )
            
            // Be more specific about what we want
            request.resultTypes = [.pointOfInterest]
            
            print("🔍 Searching for \"\(query)\" near: \(location.coordinate.latitude), \(location.coordinate.longitude)")
            
            let search = MKLocalSearch(request: request)
            
            do {
                let response = try await search.start()
                print("Query \"\(query)\" returned \(response.mapItems.count) results")
                
                let queryBusinesses: [BusinessLocation] = response.mapItems.compactMap { mapItem in
                    guard let name = mapItem.name,
                          let businessLocation = mapItem.placemark.location else { return nil }
                    
                    let distance = location.distance(from: businessLocation)
                    let distanceInFeet = distance * metersToFeet
                    let category = categorizePlace(mapItem: mapItem)
                    
                    // Debug: Print coordinate details
                    print("\(name): lat=\(mapItem.placemark.coordinate.latitude), lon=\(mapItem.placemark.coordinate.longitude), distance=\(Int(distanceInFeet))ft")
                    
                    // Only include businesses within a reasonable distance
                    guard distanceInFeet <= maxBusinessDistance else {
                        print("⚠️ Excluding \(name) - too far: \(Int(distanceInFeet))ft")
                        return nil
                    }
                    
                    return BusinessLocation(
                        name: name,
                        category: category,
                        coordinate: mapItem.placemark.coordinate,
                        distance: distanceInFeet
                    )
                }
                
                allBusinesses.append(contentsOf: queryBusinesses)
            } catch {
                print("❌ Search failed for \"\(query)\": \(error.localizedDescription)")
            }
        }
        
        // Additional broad search to catch any missed businesses
        print("🔍 Performing broad proximity search for any missed businesses...")
        let broadRequest = MKLocalSearch.Request()
        // Don't specify a query - just search for all points of interest nearby
        let searchRadiusMeters = searchRadiusFeet / metersToFeet
        broadRequest.region = MKCoordinateRegion(
            center: location.coordinate,
            latitudinalMeters: searchRadiusMeters,
            longitudinalMeters: searchRadiusMeters
        )
        broadRequest.resultTypes = [.pointOfInterest]
        
        let broadSearch = MKLocalSearch(request: broadRequest)
        
        do {
            let broadResponse = try await broadSearch.start()
            print("Broad search returned \(broadResponse.mapItems.count) results")
            
            let broadBusinesses: [BusinessLocation] = broadResponse.mapItems.compactMap { mapItem in
                guard let name = mapItem.name,
                      let businessLocation = mapItem.placemark.location else { return nil }
                
                let distance = location.distance(from: businessLocation)
                let distanceInFeet = distance * metersToFeet
                let category = categorizePlace(mapItem: mapItem)
                
                // Only include businesses within a reasonable distance
                guard distanceInFeet <= maxBusinessDistance else {
                    return nil
                }
                
                return BusinessLocation(
                    name: name,
                    category: category,
                    coordinate: mapItem.placemark.coordinate,
                    distance: distanceInFeet
                )
            }
            
            allBusinesses.append(contentsOf: broadBusinesses)
        } catch {
            print("❌ Broad search failed: \(error.localizedDescription)")
        }
        
        // Remove duplicates based on name and approximate location
        let uniqueBusinesses = allBusinesses.reduce(into: [BusinessLocation]()) { result, business in
            let isDuplicate = result.contains { existing in
                existing.name.lowercased() == business.name.lowercased() &&
                abs(existing.coordinate.latitude - business.coordinate.latitude) < 0.0001 &&
                abs(existing.coordinate.longitude - business.coordinate.longitude) < 0.0001
            }
            if !isDuplicate {
                result.append(business)
            }
        }
        
        // Filter to businesses within final distance and sort by distance
        let filteredBusinesses = uniqueBusinesses
            .filter { $0.distance <= finalFilterDistance }
            .sorted { $0.distance < $1.distance }
        
        print("📍 Total unique businesses found: \(uniqueBusinesses.count)")
        print("📍 After filtering to \(Int(finalFilterDistance))ft: \(filteredBusinesses.count)")
        
        return filteredBusinesses
    }
    
    private func categorizePlace(mapItem: MKMapItem) -> MerchantCategory {
        guard let pointOfInterestCategory = mapItem.pointOfInterestCategory else {
            return .other
        }
        
        switch pointOfInterestCategory {
        case .foodMarket, .store:
            return .grocery
        case .gasStation:
            return .gasStation
        case .restaurant, .cafe, .bakery:
            return .restaurant
        case .store:
            return .retail
        case .pharmacy:
            return .pharmacy
        case .hotel:
            return .hotel
        case .theater, .movieTheater, .nightlife:
            return .entertainment
        case .airport, .publicTransport:
            return .travel
        default:
            // Try to categorize by name keywords - enhanced detection
            let name = mapItem.name?.lowercased() ?? ""
            
            // Food & Restaurants - expanded keywords
            if name.contains("restaurant") || name.contains("cafe") || name.contains("food") ||
               name.contains("sandwich") || name.contains("sub") || name.contains("deli") ||
               name.contains("pizza") || name.contains("burger") || name.contains("taco") ||
               name.contains("sushi") || name.contains("grill") || name.contains("kitchen") ||
               name.contains("eatery") || name.contains("bistro") || name.contains("diner") ||
               name.contains("fast food") || name.contains("bakery") || name.contains("donut") ||
               name.contains("ice cream") || name.contains("frozen yogurt") || name.contains("bar") ||
               name.contains("pub") || name.contains("barbecue") || name.contains("bbq") ||
               name.contains("steakhouse") || name.contains("seafood") || name.contains("chicken") ||
               name.contains("noodle") || name.contains("ramen") || name.contains("pho") {
                return .restaurant
                
            // Grocery & Markets - expanded keywords
            } else if name.contains("grocery") || name.contains("supermarket") || name.contains("market") ||
                      name.contains("convenience") || name.contains("food store") || name.contains("mart") ||
                      name.contains("food mart") || name.contains("mini mart") {
                return .grocery
                
            // Gas Stations - expanded keywords
            } else if name.contains("gas") || name.contains("fuel") || name.contains("petrol") ||
                      name.contains("shell") || name.contains("chevron") || name.contains("exxon") ||
                      name.contains("mobil") || name.contains("bp") || name.contains("texaco") ||
                      name.contains("arco") || name.contains("marathon") || name.contains("speedway") {
                return .gasStation
                
            // Pharmacies - expanded keywords
            } else if name.contains("pharmacy") || name.contains("drug") || name.contains("cvs") ||
                      name.contains("walgreens") || name.contains("rite aid") || name.contains("medical") {
                return .pharmacy
                
            // Hotels - expanded keywords
            } else if name.contains("hotel") || name.contains("motel") || name.contains("inn") ||
                      name.contains("lodge") || name.contains("resort") || name.contains("suites") {
                return .hotel
                
            // Entertainment - expanded keywords
            } else if name.contains("theater") || name.contains("cinema") || name.contains("movie") ||
                      name.contains("bowling") || name.contains("arcade") || name.contains("club") ||
                      name.contains("gym") || name.contains("fitness") {
                return .entertainment
                
            // Travel - expanded keywords
            } else if name.contains("airport") || name.contains("train") || name.contains("bus") ||
                      name.contains("taxi") || name.contains("uber") || name.contains("lyft") {
                return .travel
                
            // Retail - expanded keywords
            } else if name.contains("store") || name.contains("shop") || name.contains("mall") ||
                      name.contains("retail") || name.contains("boutique") || name.contains("outlet") {
                return .retail
                
            } else {
                return .other
            }
        }
    }
}

// MARK: - CLLocationManagerDelegate
extension LocationManager: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        currentLocation = location
        
        // Automatically search for nearby businesses when location updates
        Task {
            await searchNearbyBusinesses()
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        errorMessage = "Location error: \(error.localizedDescription)"
    }
    
    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        authorizationStatus = status
        
        switch status {
        case .authorizedWhenInUse, .authorizedAlways:
            startLocationUpdates()
        case .denied, .restricted:
            errorMessage = "Location access denied. Please enable location services in Settings."
        case .notDetermined:
            requestLocationPermission()
        @unknown default:
            break
        }
    }
}
