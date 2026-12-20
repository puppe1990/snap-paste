import Foundation

public enum CaptureAction: String, Codable, Equatable, CaseIterable {
  case saveToDownloadsAndCopyPath
  case copyImageAndPaste
}
