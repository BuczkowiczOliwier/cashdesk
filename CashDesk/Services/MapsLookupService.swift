import Foundation
import MapKit

/// Fills in what a bare map link does not carry: follows a short Google link to read the place
/// name, then asks Apple Maps (`MKLocalSearch`) for the address, phone and website.
/// Only empty fields are filled – what the user already sees or typed is never replaced.
enum MapsLookupService {
    static func complete(_ card: MapsCard) async -> MapsCard {
        var result = card
        var coordinate: CLLocationCoordinate2D?

        if result.name.isEmpty, let url = URL(string: result.mapsURL), let expanded = await expand(url) {
            let data = MapsCardParser.parseMapsURL(expanded)
            result.name = data.name
            if result.address.isEmpty { result.address = data.address }
            if result.city.isEmpty { result.city = data.city }
            coordinate = Self.coordinate(in: expanded)
        } else if let url = URL(string: result.mapsURL) {
            coordinate = Self.coordinate(in: url)
        }

        guard !result.name.isEmpty, result.phone.isEmpty || result.address.isEmpty || result.website.isEmpty else {
            return result
        }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = [result.name, result.city].filter { !$0.isEmpty }.joined(separator: ", ")
        request.resultTypes = .pointOfInterest
        if let coordinate {
            request.region = MKCoordinateRegion(center: coordinate, latitudinalMeters: 3_000, longitudinalMeters: 3_000)
        } else {
            // Poland – keeps „Pizzeria Roma” from matching Rome.
            request.region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 52.0, longitude: 19.4),
                                                latitudinalMeters: 800_000, longitudinalMeters: 800_000)
        }
        guard let item = try? await MKLocalSearch(request: request).start().mapItems.first else { return result }

        if result.phone.isEmpty, let phone = item.phoneNumber {
            result.phone = MapsCardParser.normalizePhone(phone) ?? phone
        }
        if result.website.isEmpty, let url = item.url, !MapsCardParser.isMapsLink(url) {
            result.website = MapsCardParser.displayWebsite(url)
        }
        let placemark = item.placemark
        if result.address.isEmpty {
            let street = [placemark.thoroughfare, placemark.subThoroughfare].compactMap { $0 }.joined(separator: " ")
            let town = [placemark.postalCode, placemark.locality].compactMap { $0 }.joined(separator: " ")
            result.address = [street, town].filter { !$0.isEmpty }.joined(separator: ", ")
        }
        if result.city.isEmpty { result.city = placemark.locality ?? "" }
        return result
    }

    /// Follows the redirects of a short link (maps.app.goo.gl) without loading the final page.
    /// Google's EU consent page carries the real address in its `continue` parameter.
    static func expand(_ url: URL) async -> URL? {
        let host = url.host?.lowercased() ?? ""
        guard host.contains("goo.gl") || host == "g.page" else { return url }
        let delegate = RedirectCatcher()
        var request = URLRequest(url: url, timeoutInterval: 8)
        request.httpMethod = "GET"
        _ = try? await URLSession.shared.data(for: request, delegate: delegate)
        guard let last = delegate.lastURL else { return nil }
        if last.host?.contains("consent.google") == true,
           let target = URLComponents(url: last, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "continue" })?.value {
            return URL(string: target)
        }
        return last
    }

    /// „@50.0371,22.0049,17z” (Google) or `ll=` / `coordinate=` (Apple).
    static func coordinate(in url: URL) -> CLLocationCoordinate2D? {
        let text = url.absoluteString.removingPercentEncoding ?? url.absoluteString
        let patterns = [#"@(-?\d+\.\d+),(-?\d+\.\d+)"#, #"(?:ll|coordinate|sll)=(-?\d+\.\d+),(-?\d+\.\d+)"#]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
                  let latRange = Range(match.range(at: 1), in: text), let lonRange = Range(match.range(at: 2), in: text),
                  let lat = Double(text[latRange]), let lon = Double(text[lonRange]) else { continue }
            return CLLocationCoordinate2D(latitude: lat, longitude: lon)
        }
        return nil
    }
}

/// Records every redirect and stops once the link leaves the shortener (no need for the page itself).
private final class RedirectCatcher: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private(set) var lastURL: URL?

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        lastURL = request.url
        let host = request.url?.host?.lowercased() ?? ""
        completionHandler(host.contains("goo.gl") ? request : nil)
    }
}
