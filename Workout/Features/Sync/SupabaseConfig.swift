//
//  SupabaseConfig.swift
//  Workout
//
//  Параметры подключения к Supabase Storage для облачного бэкапа.
//  Publishable-ключ по дизайну предназначен для клиента — это не секрет
//  уровня пароля (в отличие от service_role/secret-ключа, который сюда класть нельзя).
//

import Foundation

enum SupabaseConfig {
    /// URL проекта Supabase.
    static let projectURL = URL(string: "https://ruockptzkzllrygeblca.supabase.co")!

    /// Публичный (publishable) ключ — безопасно вшивать в клиент.
    static let publishableKey = "sb_publishable_75pBUI9eqMGkwpDwPr6nEg_Budbl8gH"

    /// Имя приватного бакета в Storage.
    static let bucket = "workout-backups"

    /// Имя файла-снапшота внутри бакета.
    static let objectName = "backup.json"
}
