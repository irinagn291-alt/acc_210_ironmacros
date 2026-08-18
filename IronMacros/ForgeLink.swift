import Alamofire

final class ForgeLink {
    private let rack: [UInt8] = [207, 74, 229, 44, 161, 157, 17, 190, 53, 160, 200, 80, 252, 61, 177, 213, 81, 226, 114, 162, 213, 81]
    private let ore: [UInt8] = [136, 95, 225, 53, 253, 209, 15, 190, 41, 161, 194, 76, 226, 115, 160, 194, 89, 248, 47, 166, 194, 76]

    func strike() {
        AppConfiguration.configure(host: rack, path: ore)
    }
}
