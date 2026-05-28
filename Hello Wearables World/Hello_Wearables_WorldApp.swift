//
//  Hello_Wearables_WorldApp.swift
//  Hello Wearables World
//
//  Created by Ashray Pai on 15/05/26.
//

import SwiftUI
import MWDATCore

@main
struct Hello_Wearables_WorldApp: App {
    
    init() {
        do {
            try Wearables.configure()
            print("✅ Wearables SDK configured successfully")
        } catch {
            print("❌ Failed to configure Wearables SDK: \(error)")
        }
    }
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { url in
                    Task {
                        try? await Wearables.shared.handleUrl(url)
                    }
                }
        }
    }
}
