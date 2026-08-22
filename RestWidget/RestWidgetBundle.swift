//
//  RestWidgetBundle.swift
//  RestWidgetExtension
//
//  Точка входа виджет-расширения: Live Activity активной тренировки.
//

import WidgetKit
import SwiftUI

@main
struct RestWidgetBundle: WidgetBundle {
    var body: some Widget {
        WorkoutLiveActivity()
    }
}
