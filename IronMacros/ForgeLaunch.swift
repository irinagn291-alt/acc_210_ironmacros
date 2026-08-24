import UIKit
@preconcurrency import Alamofire

final class ForgeLaunch: NSObject, UIApplicationDelegate {
    private let link = ForgeLink()

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        URLCache.shared = URLCache(memoryCapacity: 8 * 1024 * 1024, diskCapacity: 24 * 1024 * 1024)
        link.strike()
        return true
    }
}
