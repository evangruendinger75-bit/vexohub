import Foundation

/// Datenformate des VexoClips-Servers (gleiche Felder wie im Web-Panel).
struct ClipInfo: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let score: Double?
    let duration: Double
    let group: String
    let reason: String?
    let created: Double
    let kept: Bool
    let has_thumb: Bool
    let has_clip: Bool
}

struct Segment: Codable, Hashable {
    var start: Double
    var end: Double
    var mute: Bool?
    var volume: Int?
}

struct Line: Codable, Hashable {
    var start: Double
    var end: Double
    var text: String
}

struct UploadText: Codable, Hashable {
    var caption: String?
    var hashtags: String?
}

struct ClipDetail: Codable {
    let id: String
    var title: String
    var segments: [Segment]
    var lines: [Line]
    let source_duration: Double?
    let has_clip: Bool
    let has_source: Bool?
    let render: String?
    let duration: Double?
    var upload: UploadText?
    let kept: Bool?
    let uploading: String?
}

struct StreamInfo: Codable, Identifiable, Hashable {
    var id: String { url }
    let url: String
    let enabled: Bool
    let state: String
    let clips: Int?
    let last_log: String?
    let error: String?
}

struct Job: Codable, Identifiable, Hashable {
    let id: String
    let url: String
    let state: String
    let progress: Double?
    let clips: Int?
    let error: String?
    let started: Double
}

struct TikTokVideo: Codable, Hashable, Identifiable {
    let id: String
    let title: String?
    let video_description: String?
    let create_time: Double?
    let view_count: Int?
    let like_count: Int?
    let comment_count: Int?
    let share_count: Int?
}

struct HistoryRow: Codable, Hashable, Identifiable {
    var id: String { day }
    let day: String
    let views: Int?
    let likes: Int?
    let followers: Int?
}

struct TikTokStats: Codable {
    let at: String?
    let videos: [TikTokVideo]?
    let followers: Int?
    let history: [HistoryRow]?
}

struct ServerSettings: Codable {
    var min_score: Double?
    var notify_min: Double?
    var keep_days: Double?
    var apns_team: String?
    let push_key: Bool?
    let push_devices: Int?
}

struct Assets: Codable {
    let layouts: [String]
    let captions: [String]
    let langs: [String: String]
}

struct ServerStatus: Codable {
    let version: String?
    let clips: Int?
}
