import SwiftUI

/// A team's crest from ESPN's image library, resized by their server to keep downloads small.
struct Crest: View {
    let teamID: String
    var size: CGFloat = 22

    @Environment(\.colorScheme) private var colorScheme
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFit()
            } else {
                Image(systemName: "shield").resizable().scaledToFit()
                    .foregroundStyle(.quaternary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .task(id: "\(teamID)-\(colorScheme)") {
            image = await CrestStore.image(
                teamID: teamID, dark: colorScheme == .dark, pixels: size > 32 ? 192 : 72)
        }
    }
}

@MainActor
private enum CrestStore {
    private static let cache = NSCache<NSURL, UIImage>()

    static func image(teamID: String, dark: Bool, pixels: Int) async -> UIImage? {
        // A few teams have no dark version, so fall back to the standard one.
        for folder in dark ? ["500-dark", "500"] : ["500"] {
            guard let url = URL(
                string: "https://a.espncdn.com/combiner/i?img=/i/teamlogos/soccer/\(folder)/\(teamID).png&w=\(pixels)&h=\(pixels)")
            else { continue }
            if let cached = cache.object(forKey: url as NSURL) { return cached }

            let request = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad)
            guard let (data, response) = try? await URLSession.shared.data(for: request),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let image = UIImage(data: data)
            else { continue }
            cache.setObject(image, forKey: url as NSURL)
            return image
        }
        return nil
    }
}
