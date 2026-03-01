//
//  Item.swift
//  oxford swipe
//
//  Created by Yiğit on 28.02.2026.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
