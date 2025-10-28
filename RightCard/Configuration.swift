//
//  Configuration.swift
//  RightCard
//
//  Created by Vatsal Chandel on 10/27/25.
//

import Foundation

/*
 IMPORTANT: Add these keys to your Info.plist file:
 
 <key>NSLocationWhenInUseUsageDescription</key>
 <string>RightCard needs your location to find nearby businesses and recommend the best credit card to use based on merchant categories and your card rewards.</string>
 
 <key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
 <string>RightCard needs your location to find nearby businesses and recommend the best credit card to use based on merchant categories and your card rewards.</string>
 */

struct AppConfig {
    static let maxBusinessSearchRadius: Double = 50.0 // meters
    static let locationUpdateDistance: Double = 10.0 // meters
    
    // Default sample cards for new users
    static let shouldAddSampleCards = true
    
    // Card validation
    static let maxCardNameLength = 50
    static let requiredLastFourDigits = 4
}