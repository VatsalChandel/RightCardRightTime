//
//  CardManagementView.swift
//  RightCard
//
//  Created by Vatsal Chandel on 10/27/25.
//

import SwiftUI

struct CardManagementView: View {
    @ObservedObject var cardManager: CreditCardManager
    @Environment(\.dismiss) private var dismiss
    @State private var showingAddEditCard = false
    @State private var cardToEdit: CreditCard?
    @State private var showingDeleteConfirmation = false
    @State private var indexSetToDelete: IndexSet?
    
    var body: some View {
        NavigationStack {
            List {
                ForEach(cardManager.creditCards) { card in
                    CardRowView(card: card) {
                        // Edit card
                        cardToEdit = card
                        showingAddEditCard = true
                    }
                }
                .onDelete { indexSet in
                    indexSetToDelete = indexSet
                    showingDeleteConfirmation = true
                }
            }
            .navigationTitle("My Credit Cards")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Add Card") {
                        cardToEdit = nil
                        showingAddEditCard = true
                    }
                }
            }
            .sheet(isPresented: $showingAddEditCard) {
                AddEditCardView(cardManager: cardManager, cardToEdit: cardToEdit)
            }
            .alert("Delete Card", isPresented: $showingDeleteConfirmation) {
                Button("Delete", role: .destructive) {
                    if let indexSet = indexSetToDelete {
                        deleteCards(offsets: indexSet)
                    }
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Are you sure you want to delete this credit card? This action cannot be undone.")
            }
        }
    }
    
    private func deleteCards(offsets: IndexSet) {
        for index in offsets {
            cardManager.removeCard(at: index)
        }
    }
}

struct CardRowView: View {
    let card: CreditCard
    let onEdit: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(card.name)
                        .font(.headline)
                    Text(card.issuer)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 2) {
                    Text("•••• \(card.lastFourDigits)")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    Text("Default: \(String(format: "%.1f", card.defaultRewardRate))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            
            if !card.rewards.isEmpty {
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 4) {
                    ForEach(Array(card.rewards.keys), id: \.self) { category in
                        HStack {
                            Image(systemName: category.icon)
                                .font(.caption2)
                                .foregroundStyle(.blue)
                            Text(category.displayName)
                                .font(.caption2)
                            Spacer()
                            Text("\(String(format: "%.1f", card.rewards[category]!))%")
                                .font(.caption2)
                                .fontWeight(.medium)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color(.systemGray6))
                        .cornerRadius(4)
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            onEdit()
        }
    }
}

struct AddEditCardView: View {
    @ObservedObject var cardManager: CreditCardManager
    @Environment(\.dismiss) private var dismiss
    
    let cardToEdit: CreditCard?
    
    @State private var name = ""
    @State private var issuer = ""
    @State private var lastFourDigits = ""
    @State private var defaultRewardRate = 1.0
    @State private var categoryRewards: [MerchantCategory: Double] = [:]
    
    private var isEditing: Bool {
        cardToEdit != nil
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Card Information") {
                    TextField("Card Name", text: $name)
                        .textInputAutocapitalization(.words)
                    TextField("Issuer", text: $issuer)
                        .textInputAutocapitalization(.words)
                    
                    HStack {
                        TextField("Last 4 Digits", text: $lastFourDigits)
                            .keyboardType(.numberPad)
                            .onChange(of: lastFourDigits) { oldValue, newValue in
                                // Limit to 4 digits
                                if newValue.count > 4 {
                                    lastFourDigits = String(newValue.prefix(4))
                                }
                                // Only allow digits
                                lastFourDigits = lastFourDigits.filter { $0.isNumber }
                            }
                        
                        if lastFourDigits.count == 4 {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        } else if !lastFourDigits.isEmpty {
                            Image(systemName: "exclamationmark.circle.fill")
                                .foregroundStyle(.orange)
                        }
                    }
                    
                    if !lastFourDigits.isEmpty && lastFourDigits.count != 4 {
                        Text("Please enter exactly 4 digits")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
                
                Section {
                    HStack {
                        Text("Default Rate")
                        Spacer()
                        TextField("", value: $defaultRewardRate, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 60)
                            .keyboardType(.decimalPad)
                        Text("%")
                    }
                    
                    ForEach(MerchantCategory.allCases) { category in
                        HStack {
                            Image(systemName: category.icon)
                                .foregroundStyle(.blue)
                            Text(category.displayName)
                            Spacer()
                            TextField("", value: Binding(
                                get: { categoryRewards[category] ?? 0 },
                                set: { newValue in
                                    if newValue > 0 {
                                        categoryRewards[category] = newValue
                                    } else {
                                        categoryRewards.removeValue(forKey: category)
                                    }
                                }
                            ), format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 60)
                            .keyboardType(.decimalPad)
                            Text("%")
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Reward Rates")
                } footer: {
                    Text("Enter specific reward rates for categories. Leave at 0 to use the default rate. The default rate applies to all other purchases.")
                        .font(.caption)
                }
            }
            .navigationTitle(isEditing ? "Edit Credit Card" : "Add Credit Card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveCard()
                    }
                    .disabled(name.isEmpty || issuer.isEmpty || lastFourDigits.count != 4)
                }
            }
            .onAppear {
                loadCardData()
            }
        }
    }
    
    private func loadCardData() {
        if let card = cardToEdit {
            name = card.name
            issuer = card.issuer
            lastFourDigits = card.lastFourDigits
            defaultRewardRate = card.defaultRewardRate
            categoryRewards = card.rewards
        }
    }
    
    private func saveCard() {
        if let existingCard = cardToEdit {
            // Update existing card
            let updatedCard = CreditCard(
                id: existingCard.id, // Preserve the original ID
                name: name,
                issuer: issuer,
                lastFourDigits: lastFourDigits,
                rewards: categoryRewards,
                defaultRewardRate: defaultRewardRate
            )
            
            cardManager.updateCard(updatedCard)
        } else {
            // Add new card
            let card = CreditCard(
                name: name,
                issuer: issuer,
                lastFourDigits: lastFourDigits,
                rewards: categoryRewards,
                defaultRewardRate: defaultRewardRate
            )
            cardManager.addCard(card)
        }
        
        dismiss()
    }
}

struct AllRecommendationsView: View {
    let business: BusinessLocation
    let recommendations: [CardRecommendation]
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                // Business Info Header
                VStack(alignment: .leading, spacing: 8) {
                    Text(business.name)
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    HStack {
                        Image(systemName: business.category.icon)
                        Text(business.category.displayName)
                        Spacer()
                        Text("\(Int(business.distance))ft away")
                            .foregroundStyle(.secondary)
                    }
                    .font(.subheadline)
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(12)
                
                // All Recommendations
                Text("All Your Cards")
                    .font(.headline)
                
                LazyVStack(spacing: 8) {
                    ForEach(Array(recommendations.enumerated()), id: \.element.id) { index, recommendation in
                        RecommendationCardView(
                            recommendation: recommendation,
                            isTopChoice: index == 0
                        )
                    }
                }
                
                Spacer()
            }
            .padding()
            .navigationTitle("Card Recommendations")
            .navigationBarTitleDisplayMode(.inline)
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
    CardManagementView(cardManager: CreditCardManager())
}
