# RightCard - Proximity-Based Credit Card Notifications

## Overview

The RightCard app now includes intelligent location-based notifications that automatically suggest the best credit card to use when you're near businesses. 

## How It Works

### Proximity Detection
- The app continuously monitors your location and nearby businesses
- When you come within **20 feet** of a business location, the app starts tracking your "dwell time"
- If you remain within this 20-foot radius for **5 minutes or more**, you'll receive a notification

### Smart Card Recommendations
- The notification shows your best credit card for that specific business category
- Recommendations are based on your cards' reward rates for different merchant categories
- For example, if you're at a restaurant and have a card with 4% back on dining, that card will be recommended

### Supported Business Categories
- 🛒 Grocery Stores
- ⛽ Gas Stations  
- 🍽️ Restaurants
- 🛍️ Retail Stores
- 💊 Pharmacies
- ✈️ Travel
- 🎬 Entertainment
- 🏨 Hotels
- 🏢 Other businesses

## Features

### Automatic Monitoring
- No manual interaction required
- Runs in the background when location services are enabled
- Respects iOS battery optimization

### Privacy & Permissions
- Requires "Location When In Use" permission
- Requires notification permissions for card suggestions
- All processing happens on-device - no data is sent to external servers

### Customizable Cards
- Add your own credit cards with specific reward rates
- Set different rates for different categories
- Edit or remove cards anytime through the "Cards" management screen

### Debug Features
- "Proximity Status" view shows which businesses you're currently monitoring
- Displays dwell time for locations you're near
- Shows notification status for each location

## Technical Implementation

### Key Components

1. **ProximityNotificationManager**: Core service that handles proximity detection and notifications
2. **LocationManager**: Manages GPS tracking and business discovery
3. **CreditCardManager**: Handles card recommendations based on merchant categories

### Notification Logic

```
User approaches business → Distance ≤ 20 feet → Start timer
↓
User stays nearby → Timer reaches 5 minutes → Send notification
↓
User leaves area → Reset timer → Stop monitoring for that location
```

### Performance Considerations
- Uses CoreLocation's distance filtering to minimize battery usage
- Only processes businesses within 500 feet for initial discovery
- Efficiently manages memory by removing tracking data for distant businesses

## Usage Instructions

### Setup
1. Grant location permissions when prompted
2. Grant notification permissions when prompted
3. Add your credit cards in the "Cards" section
4. The app will automatically start monitoring when you move around

### Getting Notifications
1. Approach any business within 20 feet
2. Stay in that area for 5+ minutes
3. Receive notification with your best card recommendation
4. Tap notification to see more details (future enhancement)

### Troubleshooting
- Check that location services are enabled in iOS Settings
- Verify notification permissions are granted
- Ensure you have at least one credit card added
- Use the "Proximity Status" view to see what's being monitored

## Future Enhancements

Potential improvements could include:
- Customizable distance thresholds
- Adjustable dwell time requirements
- Historical spending analysis
- Integration with calendar events
- Merchant-specific card recommendations beyond categories