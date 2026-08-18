import Foundation

struct OpenCatalogGateway: CatalogGateway {
    func search(_ query: String) async throws -> [MacroPacket] {
        var c = URLComponents(string: "https://world.openfoodfacts.org/api/v2/search")
        c?.queryItems = [
            .init(name: "search_terms", value: query),
            .init(name: "page_size", value: "12"),
            .init(name: "fields", value: "code,product_name,brands,image_front_small_url,image_url,nutriments")
        ]
        guard let url = c?.url else { return [] }
        let page: ForgeSearchEnvelope = try await decode(url)
        return (page.products ?? []).compactMap { $0.packet() }
    }

    func barcode(_ raw: String) async throws -> MacroPacket {
        let codes = CatalogCodeSplitter.digits(in: raw)
        for code in codes {
            guard let url = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(code).json") else { continue }
            let leaf: ForgeSKULeaf = try await decode(url)
            if leaf.status == 1, let packet = leaf.product?.packet() { return packet }
        }
        throw NSError(domain: "OpenCatalog", code: 404)
    }

    private func decode<T: Decodable>(_ url: URL) async throws -> T {
        var req = URLRequest(url: url)
        req.setValue("IronMacros/1.0 (lift tracker; iOS)", forHTTPHeaderField: "User-Agent")
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else {
            throw NSError(domain: "OpenCatalog", code: (resp as? HTTPURLResponse)?.statusCode ?? 0)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}

private struct ForgeSearchEnvelope: Decodable {
    let products: [ForgeRow]?
}

private struct ForgeSKULeaf: Decodable {
    let status: Int?
    let product: ForgeRow?
}

private struct ForgeRow: Decodable {
    let code: String?
    let product_name: String?
    let brands: String?
    let image_front_small_url: String?
    let image_url: String?
    let nutriments: [String: FlexNum]?

    func packet() -> MacroPacket? {
        let title = (product_name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }
        let n = nutriments ?? [:]
        let kcalDirect = n["energy-kcal_100g"]?.value ?? 0
        let kj = n["energy_100g"]?.value ?? 0
        return MacroPacket(
            sku: code ?? title,
            title: title,
            brand: brands ?? "",
            kcal100: kcalDirect > 0 ? kcalDirect : kj / 4.184,
            protein100: n["proteins_100g"]?.value ?? 0,
            carbs100: n["carbohydrates_100g"]?.value ?? 0,
            fat100: n["fat_100g"]?.value ?? 0,
            fiber100: n["fiber_100g"]?.value ?? 0,
            sugar100: n["sugars_100g"]?.value ?? 0,
            salt100: n["salt_100g"]?.value ?? 0,
            artURL: image_front_small_url ?? image_url ?? ""
        )
    }
}

private struct FlexNum: Decodable {
    let value: Double
    init(from decoder: Decoder) throws {
        let box = try decoder.singleValueContainer()
        if let d = try? box.decode(Double.self) { value = d; return }
        if let i = try? box.decode(Int.self) { value = Double(i); return }
        value = Double((try? box.decode(String.self)) ?? "") ?? 0
    }
}
