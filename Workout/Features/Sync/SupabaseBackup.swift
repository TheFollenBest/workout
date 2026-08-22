//
//  SupabaseBackup.swift
//  Workout
//
//  Тонкий клиент Supabase Storage: заливка и скачивание файла-снапшота
//  через REST (URLSession). Приватный бакет, доступ по publishable-ключу.
//

import Foundation

enum SupabaseError: LocalizedError {
    /// В облаке ещё нет резервной копии.
    case notFound
    /// Ошибка на стороне сервера/политик доступа.
    case server(status: Int, message: String)
    case invalidResponse
    /// Адрес проекта не разрешается в IP: проект приостановлен или удалён.
    case projectUnreachable
    /// Нет сети на устройстве.
    case offline

    var errorDescription: String? {
        switch self {
        case .notFound:
            return "В облаке ещё нет резервной копии. Сначала выгрузите её с этого устройства."
        case .server(let status, let message):
            return "Ошибка сервера (\(status)). \(message)"
        case .invalidResponse:
            return "Некорректный ответ сервера."
        case .projectUnreachable:
            return "Проект Supabase недоступен: адрес \(SupabaseConfig.projectURL.host() ?? "проекта") не отвечает. Обычно так выглядит приостановленный или удалённый проект — проверьте его в панели Supabase."
        case .offline:
            return "Нет соединения с интернетом."
        }
    }
}

enum SupabaseBackup {

    /// Адрес объекта в приватном бакете (аутентифицированный эндпоинт).
    private static var objectURL: URL {
        SupabaseConfig.projectURL
            .appending(path: "storage/v1/object/\(SupabaseConfig.bucket)/\(SupabaseConfig.objectName)")
    }

    private static func authorize(_ request: inout URLRequest) {
        request.setValue(SupabaseConfig.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(SupabaseConfig.publishableKey)", forHTTPHeaderField: "Authorization")
    }

    /// Заливает снапшот, создавая или перезаписывая файл (upsert).
    static func upload(_ data: Data) async throws {
        var request = URLRequest(url: objectURL)
        request.httpMethod = "POST"
        authorize(&request)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("true", forHTTPHeaderField: "x-upsert")
        request.httpBody = data

        let (respData, response) = try await send(request)
        try validate(response, data: respData)
    }

    /// Скачивает снапшот. Бросает `.notFound`, если файла ещё нет.
    static func download() async throws -> Data {
        var request = URLRequest(url: objectURL)
        request.httpMethod = "GET"
        authorize(&request)

        let (data, response) = try await send(request)
        try validate(response, data: data)
        return data
    }

    // MARK: - Транспорт

    /// Сетевые ошибки переводятся в понятные: «сервер не найден» на практике
    /// означает приостановленный проект, а не поломку приложения.
    private static func send(_ request: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await URLSession.shared.data(for: request)
        } catch let error as URLError {
            switch error.code {
            case .cannotFindHost, .dnsLookupFailed, .cannotConnectToHost:
                throw SupabaseError.projectUnreachable
            case .notConnectedToInternet, .networkConnectionLost, .timedOut:
                throw SupabaseError.offline
            default:
                throw error
            }
        }
    }

    // MARK: - Разбор ответа

    private static func validate(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else { throw SupabaseError.invalidResponse }
        if (200...299).contains(http.statusCode) { return }

        let message = self.message(from: data)
        let lower = message.lowercased()
        if lower.contains("bucket not found") {
            throw SupabaseError.server(
                status: http.statusCode,
                message: "Бакет «\(SupabaseConfig.bucket)» не найден. Создайте его в Supabase → Storage."
            )
        }
        if http.statusCode == 404 || lower.contains("not found") {
            throw SupabaseError.notFound
        }
        throw SupabaseError.server(status: http.statusCode, message: message)
    }

    private static func message(from data: Data) -> String {
        if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let m = obj["message"] as? String { return m }
            if let e = obj["error"] as? String { return e }
        }
        return String(data: data, encoding: .utf8) ?? "Неизвестная ошибка"
    }
}
