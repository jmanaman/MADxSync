//
//  SourceMap.swift
//  MADxSync
//
//  THE MAP: the district's sources on an Apple map, in the Hub's colours.
//
//  It draws what Field/FieldBook.swift hands it and tells the screen which source
//  was tapped. It works out no colour and no shape of its own: both come from the
//  Hub's files. It saves nothing.
//
//  How it is drawn (the Hub's own look, from its js/fieldMap.js lookOf):
//    - a field: filled in its colour, a thin white edge
//    - a line: drawn in its colour
//    - a point: a dot in its colour, drawn only from close in (the Hub's own
//      zooms), because a district can have thousands of them
//    - the district's border: a dashed line, and everything outside it dimmed
//    - the source he tapped: ringed
//
//  Fields and lines of one colour are handed to the map as ONE piece, and all the
//  points as one piece, so thousands of sources draw as a handful of things.
//
//  Added Dec 23 2026 with App 3.
//

import Foundation
import CoreGraphics
import SwiftUI
import UIKit
import MapKit
import CoreLocation

/// "#00ff88" to a colour.
enum HubColor {
    nonisolated static func ui(_ hex: String, alpha: CGFloat = 1) -> UIColor {
        var text = hex.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("#") { text.removeFirst() }
        if text.count == 3 { text = text.map { "\($0)\($0)" }.joined() }
        guard text.count == 6, let value = UInt32(text, radix: 16) else { return UIColor.gray.withAlphaComponent(alpha) }
        return UIColor(red: CGFloat((value >> 16) & 0xFF) / 255, green: CGFloat((value >> 8) & 0xFF) / 255, blue: CGFloat(value & 0xFF) / 255, alpha: alpha)
    }
}

/// The geometry of finding what a finger tapped. Kept apart from the map so a test can check it.
enum MapHit {
    /// How far (in the map's own units) a point is from the nearest part of a line.
    nonisolated static func distance(_ p: MKMapPoint, toLine line: [MKMapPoint]) -> Double {
        guard line.count >= 2 else { return line.first.map { hypot($0.x - p.x, $0.y - p.y) } ?? .infinity }
        var best = Double.infinity
        for i in 1..<line.count {
            let a = line[i - 1], b = line[i]
            let dx = b.x - a.x, dy = b.y - a.y
            let length = dx * dx + dy * dy
            var t = length == 0 ? 0 : ((p.x - a.x) * dx + (p.y - a.y) * dy) / length
            t = max(0, min(1, t))
            best = min(best, hypot(a.x + t * dx - p.x, a.y + t * dy - p.y))
        }
        return best
    }

    /// Is the point inside the edge? (An edge is a closed run of points.)
    nonisolated static func inside(_ p: MKMapPoint, edge: [MKMapPoint]) -> Bool {
        guard edge.count >= 3 else { return false }
        var isIn = false
        var j = edge.count - 1
        for i in 0..<edge.count {
            let a = edge[i], b = edge[j]
            if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { isIn.toggle() }
            j = i
        }
        return isIn
    }

    /// Inside a field: inside the outer edge of one of its parts, and not in one of that part's holes.
    nonisolated static func inside(_ p: MKMapPoint, areas: [[[MKMapPoint]]]) -> Bool {
        for rings in areas {
            guard let outer = rings.first, inside(p, edge: outer) else { continue }
            if !rings.dropFirst().contains(where: { inside(p, edge: $0) }) { return true }
        }
        return false
    }

    /// The zoom, counted the way the Hub's map counts it, from how many screen points one map unit covers.
    nonisolated static func zoom(scale: Double) -> Double { scale > 0 ? 20 + log2(scale) : 0 }
}

/// One source, with its shape in the map's own units, ready to be hit by a finger.
struct MapShape {
    let n: Int
    let kind: String
    let areas: [[[MKMapPoint]]]
    let lines: [[MKMapPoint]]
    let point: MKMapPoint?
    let box: MKMapRect

    init(_ s: MapSource) {
        n = s.n
        kind = s.kind
        areas = s.areas.map { $0.map { $0.map { MKMapPoint($0) } } }
        lines = s.lines.map { $0.map { MKMapPoint($0) } }
        point = s.point.map { MKMapPoint($0) }
        var rect = MKMapRect.null
        var every: [MKMapPoint] = []
        for rings in areas { for ring in rings { every.append(contentsOf: ring) } }
        for line in lines { every.append(contentsOf: line) }
        if let at = point { every.append(at) }
        for p in every { rect = rect.union(MKMapRect(x: p.x, y: p.y, width: 0, height: 0)) }
        box = rect
    }

    /// Which source a tap is on. Points win over lines, lines over fields, and of two fields the smaller wins,
    /// as on the Hub's map (the last drawn is on top). `reach`: how far off a finger may be, in map units.
    /// `zoom`: points that are not drawn at this zoom cannot be tapped.
    static func hit(_ p: MKMapPoint, in shapes: [MapShape], reach: Double, zoom: Double, showFrom: [String: Double]) -> Int? {
        var best: (n: Int, d: Double)?
        for s in shapes {
            guard let at = s.point, zoom >= (showFrom[s.kind] ?? 0) else { continue }
            let d = hypot(at.x - p.x, at.y - p.y)
            if d <= reach && d < (best?.d ?? .infinity) { best = (s.n, d) }
        }
        if let found = best { return found.n }
        for s in shapes where s.kind == "polyline" {
            guard s.box.insetBy(dx: -reach, dy: -reach).contains(p) else { continue }
            let d = s.lines.map { MapHit.distance(p, toLine: $0) }.min() ?? .infinity
            if d <= reach * 0.75 && d < (best?.d ?? .infinity) { best = (s.n, d) }
        }
        if let found = best { return found.n }
        for s in shapes where s.kind == "polygon" {
            guard s.box.contains(p), MapHit.inside(p, areas: s.areas) else { continue }
            let size = s.box.size.width * s.box.size.height
            if size < (best?.d ?? .infinity) { best = (s.n, size) }
        }
        return best?.n
    }
}

// MARK: - Every point, as one piece of the map

class SourceDotsOverlay: NSObject, MKOverlay {

    struct Dot {
        let at: MKMapPoint
        let kind: String
        let color: String
    }

    let dots: [Dot]
    let kind: String              // every dot in one of these is of one kind (ps or sd)
    /// How many screen points one of the map's own units covers RIGHT NOW (SourceMap.Coordinator.fitDots sets it).
    /// The dots are sized from this, so a dot is the same size on the glass at every zoom.
    var scale: Double = 0
    let boundingMapRect: MKMapRect

    var coordinate: CLLocationCoordinate2D {
        MKMapPoint(x: boundingMapRect.midX, y: boundingMapRect.midY).coordinate
    }

    init(dots: [Dot], kind: String) {
        self.dots = dots
        self.kind = kind
        var rect = MKMapRect.null
        for d in dots { rect = rect.union(MKMapRect(x: d.at.x, y: d.at.y, width: 0, height: 0)) }
        // (A little room round the outermost dots, so a dot on the edge is not cut in half.)
        self.boundingMapRect = rect.isNull ? rect : rect.insetBy(dx: -20000, dy: -20000)
        super.init()
    }
}

class SourceDotsRenderer: MKOverlayRenderer {

    private var colorCache: [String: CGColor] = [:]

    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        guard let overlay = overlay as? SourceDotsOverlay else { return }
        // (Whether this kind of point is on the map at all at this zoom is NOT decided here, and the dots are NOT
        // sized from the zoom this drawing is handed. The map hands it a zoom rounded to its own steps, which can be
        // well off how close in the map really is: drains were drawn that a tap could not yet pick, and close in the
        // dots shrank to specks. SourceMap.Coordinator.fitDots decides both, from the real zoom.)
        let scale = CGFloat(overlay.scale > 0 ? overlay.scale : Double(zoomScale))
        let room = 12.0 / Double(scale)
        let seen = mapRect.insetBy(dx: -room, dy: -room)
        context.setLineWidth(2.0 / scale)
        for dot in overlay.dots {
            guard seen.contains(dot.at) else { continue }
            // The Hub's look: the first kind of point a little bigger with a dark edge, the second with a grey edge.
            let first = dot.kind == "ps"
            let radius = (first ? 7.0 : 6.0) / scale
            let centre = point(for: dot.at)
            let box = CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)
            context.setFillColor(color(dot.color, alpha: 0.8))
            context.setStrokeColor(color(first ? "#333333" : "#666666", alpha: 1))
            context.fillEllipse(in: box)
            context.strokeEllipse(in: box)
        }
    }

    private func color(_ hex: String, alpha: CGFloat) -> CGColor {
        let key = hex + "/" + String(Double(alpha))
        if let kept = colorCache[key] { return kept }
        let made = HubColor.ui(hex, alpha: alpha).cgColor
        colorCache[key] = made
        return made
    }
}

// MARK: - The map itself

struct SourceMap: UIViewRepresentable {

    let picture: MapPicture?
    let drawn: Int                  // goes up when the picture or a colour changed
    @Binding var picked: Int?
    let toMe: Int                   // goes up when he asks to go back to where he is
    let swaths: [MapSwath]          // the sprays the app has counted, to draw (App 5)
    let onZoom: (Double) -> Void    // tells the screen how close in the map is

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.preferredConfiguration = MKHybridMapConfiguration(elevationStyle: .flat)
        map.showsUserLocation = true
        map.showsCompass = true
        map.showsScale = true
        map.isPitchEnabled = false
        map.isRotateEnabled = false
        map.addGestureRecognizer(UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped(_:))))
        context.coordinator.askWhereIAm()
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let c = context.coordinator
        c.owner = self
        if c.drawn != drawn {
            c.drawn = drawn
            c.draw(picture, on: map)
        }
        if c.swathsDrawn != swaths {
            c.drawSwaths(swaths, on: map)
        }
        if c.ringed != picked {
            c.ring(picked, on: map)
        }
        if c.toMe != toMe {
            c.toMe = toMe
            c.goToMe(on: map)
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {

        var owner: SourceMap
        var drawn = -1
        var toMe = 0
        var ringed: Int?
        private var shapes: [MapShape] = []
        private var picture: MapPicture?
        private var sourceOverlays: [MKOverlay] = []
        private var ringOverlays: [MKOverlay] = []
        private var swathOverlays: [MKMultiPolygon] = []
        var swathsDrawn: [MapSwath] = []
        private var dotOverlays: [SourceDotsOverlay] = []      // one for each kind of point; on the map only from close in
        private var dotsShown: Set<String> = []
        private var ringPin: MKPointAnnotation?
        private var everFit = false
        private let whereIAm = CLLocationManager()

        init(_ owner: SourceMap) { self.owner = owner }

        func askWhereIAm() {
            if whereIAm.authorizationStatus == .notDetermined { whereIAm.requestWhenInUseAuthorization() }
        }

        // ---- drawing ----

        func draw(_ now: MapPicture?, on map: MKMapView) {
            map.removeOverlays(sourceOverlays)
            map.removeOverlays(dotOverlays)
            sourceOverlays = []
            dotOverlays = []
            dotsShown = []
            picture = now
            shapes = (now?.sources ?? []).map { MapShape($0) }
            guard let now = now else { ring(nil, on: map); everFit = false; return }

            // The border, under everything: outside the district dimmed, a dashed line round it.
            if !now.border.isEmpty {
                var all = MKMapRect.null
                var holes: [MKPolygon] = []
                for edge in now.border {
                    let hole = MKPolygon(coordinates: edge, count: edge.count)
                    holes.append(hole)
                    all = all.union(hole.boundingMapRect)
                    let line = MKPolyline(coordinates: edge + [edge[0]], count: edge.count + 1)
                    line.title = "border"
                    sourceOverlays.append(line)
                }
                // (A wide frame round the district, not the whole world: a shape as big as the world draws wrongly.)
                let wide = all.insetBy(dx: -all.size.width * 6 - 2_000_000, dy: -all.size.height * 6 - 2_000_000).intersection(MKMapRect.world)
                let frame = [MKMapPoint(x: wide.minX, y: wide.minY), MKMapPoint(x: wide.maxX, y: wide.minY), MKMapPoint(x: wide.maxX, y: wide.maxY), MKMapPoint(x: wide.minX, y: wide.maxY)]
                let dim = MKPolygon(points: frame, count: frame.count, interiorPolygons: holes)
                dim.title = "dim"
                sourceOverlays.insert(dim, at: 0)
            }

            // Fields and lines: one piece for each colour.
            var fields: [String: [MKPolygon]] = [:]
            var lines: [String: [MKPolyline]] = [:]
            var dots: [String: [SourceDotsOverlay.Dot]] = [:]
            for s in now.sources {
                for rings in s.areas {
                    guard let outer = rings.first else { continue }
                    let holes = rings.dropFirst().map { MKPolygon(coordinates: $0, count: $0.count) }
                    fields[s.color, default: []].append(MKPolygon(coordinates: outer, count: outer.count, interiorPolygons: holes))
                }
                for part in s.lines {
                    lines[s.color, default: []].append(MKPolyline(coordinates: part, count: part.count))
                }
                if let at = s.point { dots[s.kind, default: []].append(SourceDotsOverlay.Dot(at: MKMapPoint(at), kind: s.kind, color: s.color)) }
            }
            for (color, list) in fields.sorted(by: { $0.key < $1.key }) {
                let piece = MKMultiPolygon(list)
                piece.title = "field"; piece.subtitle = color
                sourceOverlays.append(piece)
            }
            for (color, list) in lines.sorted(by: { $0.key < $1.key }) {
                let piece = MKMultiPolyline(list)
                piece.title = "line"; piece.subtitle = color
                sourceOverlays.append(piece)
            }
            map.addOverlays(sourceOverlays)
            for (kind, list) in dots.sorted(by: { $0.key < $1.key }) { dotOverlays.append(SourceDotsOverlay(dots: list, kind: kind)) }

            // The sprays go back over the sources.
            let again = swathsDrawn
            swathsDrawn = []
            drawSwaths(again, on: map)

            // The ring goes back on top (or comes off, if that source is gone).
            let keep = ringed
            ringed = nil
            ring(shapes.contains(where: { $0.n == keep }) ? keep : nil, on: map)
            if keep != nil && ringed == nil {
                let owner = self.owner
                DispatchQueue.main.async { owner.picked = nil }
            }

            // The first time there is something to show: show all of it.
            if !everFit {
                var all = MKMapRect.null
                for s in shapes { all = all.union(s.box) }
                if !all.isNull {
                    everFit = true
                    map.setVisibleMapRect(all, edgePadding: UIEdgeInsets(top: 40, left: 40, bottom: 40, right: 40), animated: false)
                }
            }
            fitDots(on: map)
        }

        /// How close in the map really is, counted the way the Hub's map counts it. Nothing when the map has no size yet.
        private func realZoom(of map: MKMapView) -> Double? {
            guard map.bounds.width > 0, map.visibleMapRect.size.width > 0 else { return nil }
            return MapHit.zoom(scale: Double(map.bounds.width) / map.visibleMapRect.size.width)
        }

        /// Each kind of point is on the map only from the Hub's own zoom for it, in step with what a tap can pick
        /// and with the "Zoom in to see" words: all three go by the same zoom.
        func fitDots(on map: MKMapView) {
            guard let zoom = realZoom(of: map) else { return }
            let scale = Double(map.bounds.width) / map.visibleMapRect.size.width
            for piece in dotOverlays {
                let show = zoom >= (picture?.showFrom[piece.kind] ?? 0)
                // The dots are drawn again when the map has moved in or out by a tenth or more (not on every
                // small movement of a pinch: a district can have thousands of them).
                let moved = piece.scale <= 0 || abs(scale - piece.scale) / piece.scale >= 0.1
                if moved { piece.scale = scale }
                if show && dotsShown.contains(piece.kind) && moved { map.renderer(for: piece)?.setNeedsDisplay() }
                if show == dotsShown.contains(piece.kind) { continue }
                if show { map.addOverlay(piece); dotsShown.insert(piece.kind) } else { map.removeOverlay(piece); dotsShown.remove(piece.kind) }
            }
        }

        /// The sprays the app has counted: each stretch in the Hub's own colour for the valves that were open
        /// (its js/config.js SPRAY_COLORS), over the sources and under the points.
        func drawSwaths(_ now: [MapSwath], on map: MKMapView) {
            map.removeOverlays(swathOverlays)
            swathOverlays = []
            swathsDrawn = now
            // THE NEWEST SPRAY IS ALWAYS ON TOP. The sprays come oldest first, and are put on the map in that order.
            // A run of sprays of one colour goes on as one piece of the map; a change of colour starts the next piece.
            // (A morning of valve-1 sprays is one piece. Sprays parked on one spot stack in the order they were made.)
            var runs: [(color: String, pieces: [MKPolygon])] = []
            for swath in now {
                for piece in swath.pieces where piece.points.count >= 3 {
                    let shape = MKPolygon(coordinates: piece.points, count: piece.points.count)
                    if let last = runs.indices.last, runs[last].color == piece.color { runs[last].pieces.append(shape) }
                    else { runs.append((piece.color, [shape])) }
                }
            }
            // Under the points and the ring if they are on the map now, else on top of what is there.
            var under: MKOverlay? = ringOverlays.first
            if under == nil {
                for piece in dotOverlays where dotsShown.contains(piece.kind) { under = piece; break }
            }
            for run in runs {
                let made = MKMultiPolygon(run.pieces)
                made.title = "swath"; made.subtitle = run.color
                swathOverlays.append(made)
                if let under = under { map.insertOverlay(made, below: under) } else { map.addOverlay(made) }
            }
        }

        /// Ring the source he tapped (nil: take the ring off).
        func ring(_ n: Int?, on map: MKMapView) {
            map.removeOverlays(ringOverlays)
            ringOverlays = []
            if let pin = ringPin { map.removeAnnotation(pin); ringPin = nil }
            ringed = n
            guard let n = n, let source = picture?.sources.first(where: { $0.n == n }) else { return }
            for rings in source.areas {
                guard let outer = rings.first else { continue }
                let piece = MKPolygon(coordinates: outer, count: outer.count)
                piece.title = "ring"
                ringOverlays.append(piece)
            }
            for part in source.lines {
                let piece = MKPolyline(coordinates: part, count: part.count)
                piece.title = "ring"
                ringOverlays.append(piece)
            }
            map.addOverlays(ringOverlays)
            if let at = source.point {
                let pin = MKPointAnnotation()
                pin.coordinate = at
                pin.title = source.color
                ringPin = pin
                map.addAnnotation(pin)
            }
        }

        func goToMe(on map: MKMapView) {
            guard let here = map.userLocation.location?.coordinate, CLLocationCoordinate2DIsValid(here) else { return }
            // As close as the Hub's map goes for "back to me".
            let scale = pow(2.0, (picture?.meZoom ?? 16) - 20)
            let width = Double(max(map.bounds.width, 1)) / scale
            let height = Double(max(map.bounds.height, 1)) / scale
            let centre = MKMapPoint(here)
            map.setVisibleMapRect(MKMapRect(x: centre.x - width / 2, y: centre.y - height / 2, width: width, height: height), animated: true)
        }

        // ---- taps ----

        @objc func tapped(_ tap: UITapGestureRecognizer) {
            guard let map = tap.view as? MKMapView, let zoom = realZoom(of: map) else { return }
            let at = MKMapPoint(map.convert(tap.location(in: map), toCoordinateFrom: map))
            let scale = Double(map.bounds.width) / map.visibleMapRect.size.width
            let found = MapShape.hit(at, in: shapes, reach: 22.0 / scale, zoom: zoom, showFrom: picture?.showFrom ?? [:])
            owner.picked = found
        }

        // ---- the map asks how to draw each piece ----

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            let picked = HubColor.ui(picture?.pickedColor ?? "#00d9ff")
            if let dots = overlay as? SourceDotsOverlay { return SourceDotsRenderer(overlay: dots) }
            if let piece = overlay as? MKMultiPolygon {
                let r = MKMultiPolygonRenderer(multiPolygon: piece)
                if piece.title == "swath" {
                    r.fillColor = HubColor.ui(piece.subtitle ?? "#ffff00", alpha: 0.5)
                    r.strokeColor = HubColor.ui(piece.subtitle ?? "#ffff00", alpha: 0.9)
                    r.lineWidth = 1
                    return r
                }
                r.fillColor = HubColor.ui(piece.subtitle ?? "", alpha: CGFloat(picture?.fillOpacity ?? 0.5))
                r.strokeColor = HubColor.ui(picture?.fieldOutline ?? "#ffffff", alpha: 0.8)
                r.lineWidth = 1
                return r
            }
            if let piece = overlay as? MKMultiPolyline {
                let r = MKMultiPolylineRenderer(multiPolyline: piece)
                r.strokeColor = HubColor.ui(piece.subtitle ?? "", alpha: 0.8)
                r.lineWidth = 4
                return r
            }
            if let piece = overlay as? MKPolygon {
                let r = MKPolygonRenderer(polygon: piece)
                if piece.title == "dim" {
                    r.fillColor = UIColor.black.withAlphaComponent(0.5)
                } else {
                    r.strokeColor = picked
                    r.lineWidth = 4
                }
                return r
            }
            if let piece = overlay as? MKPolyline {
                let r = MKPolylineRenderer(polyline: piece)
                if piece.title == "border" {
                    r.strokeColor = HubColor.ui(picture?.borderColor ?? "#00d9ff", alpha: 0.8)
                    r.lineWidth = 2
                    r.lineDashPattern = [5, 5]
                } else {
                    r.strokeColor = picked
                    r.lineWidth = 6
                }
                return r
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let pin = annotation as? MKPointAnnotation, pin === ringPin else { return nil }
            // The ringed point: its own colour, with the ring round it.
            let view = MKAnnotationView(annotation: annotation, reuseIdentifier: nil)
            view.frame = CGRect(x: 0, y: 0, width: 26, height: 26)
            view.layer.cornerRadius = 13
            view.layer.borderWidth = 4
            view.layer.borderColor = HubColor.ui(picture?.pickedColor ?? "#00d9ff").cgColor
            view.backgroundColor = HubColor.ui(pin.title ?? "")
            view.canShowCallout = false
            view.isUserInteractionEnabled = false
            return view
        }

        func mapViewDidChangeVisibleRegion(_ mapView: MKMapView) {
            guard let zoom = realZoom(of: mapView) else { return }
            fitDots(on: mapView)
            let owner = self.owner
            DispatchQueue.main.async { owner.onZoom(zoom) }
        }
    }
}
