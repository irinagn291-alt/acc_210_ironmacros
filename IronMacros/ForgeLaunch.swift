import UIKit
@preconcurrency import Alamofire

final class ForgeLaunch: NSObject, UIApplicationDelegate {
    private let link = ForgeLink()

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        link.strike()
        return true
    }
}
