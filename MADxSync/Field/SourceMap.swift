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
    let always: Bool          // a point that can be tapped at every zoom (a day's drains being looked over)

    init(_ s: MapSource, always: Bool = false) {
        n = s.n
        kind = s.kind
        self.always = always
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
            guard let at = s.point, s.always || zoom >= (showFrom[s.kind] ?? 0) else { continue }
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

    /// The points that are on the map at every zoom are a piece of their own. No zoom is set for this "kind", so
    /// SourceMap.Coordinator.fitDots always shows it.
    static let alwaysKind = "always"

    let dots: [Dot]
    let kind: String              // every dot in one of these is of one kind (ps or sd), or alwaysKind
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
            // (A day's drains being looked over are drawn bigger, as on the field page: they are what he is here to see.)
            let radius = (overlay.kind == SourceDotsOverlay.alwaysKind ? 9.0 : first ? 7.0 : 6.0) / scale
            let centre = point(for: dot.at)
            let box = CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)
            if TapLook.waits(dot.color) {
                // A point he marked, the mark still on this iPad: hollow, ringed in the marked colour.
                context.setFillColor(color("#ffffff", alpha: 0.9))
                context.setStrokeColor(color(TapLook.hex(dot.color), alpha: 1))
                context.setLineWidth(3.0 / scale)
                context.fillEllipse(in: box)
                context.strokeEllipse(in: box)
                context.setLineWidth(2.0 / scale)
                continue
            }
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

/// One lettered source of the spray he is being asked about: its outline in its letter's colour, and where
/// the letter stands. The same letter and colour as its row in the answer screen.
struct MapMark: Equatable {
    let letter: String
    let color: String
    let at: CLLocationCoordinate2D
    let outline: [CLLocationCoordinate2D]
    let closed: Bool
    var pinned = true               // false: only its outline is drawn (a source on the day page)
    var style = ""                  // how its outline is drawn. "": heavy, as in a question. The day page: "day", "lit", "near", "fade"
    var edge = ""                   // "lit" and "near": the colour of its edge ("": as `color`)
    var ring = ""                   // a number on the day page: the colour of its ring ("": white). Red: no amount. Violet: "source or route?" (App 39)

    static func == (a: MapMark, b: MapMark) -> Bool {
        a.ring == b.ring && a.edge == b.edge && a.style == b.style && a.pinned == b.pinned && a.letter == b.letter && a.color == b.color && a.closed == b.closed && a.at.latitude == b.at.latitude && a.at.longitude == b.at.longitude && a.outline.count == b.outline.count
    }
}

/// What the map is asked to show while one spray is asked about by itself: the middle of that spray, and the
/// sources in the question, each with its letter.
/// Places the map is to show all of. `n` goes up each time it is to move again.
struct MapFit: Equatable {
    let n: Int
    let lats: [Double]
    let lons: [Double]
}

struct MapLook: Equatable {
    let lat: Double
    let lon: Double
    var marks: [MapMark] = []
    var path: [[Double]] = []       // a DOT's breadcrumb: the path he walked, each lat then lon (dark, dashed)
    var ties: [[[Double]]] = []     // each: from a number to its source, lat then lon
    // THE DAY PAGE (App 26): one day of a DOT's work. The district's own colours are dimmed under it, so a colour
    // there means only what the Hub worked out. A number keeps the colour it was given; the one he tapped is ringed.
    var day = false
    var paths: [[[Double]]] = []    // each path he walked that day
    // The map moves to show a look only when this changes ("": every time, as a question does). The day page is
    // drawn again at every tap, and must not jump back each time: he has zoomed to where he is working.
    var fitKey = ""
    // (App 31a) A truck's day: the swaths of its sprays are drawn OVER the dark sheet (under the day's sources and numbers).
    var swathsOver = false
    // (App 31g) Fit these places, not everything on the look: he asked to be taken to one piece of work.
    var focus: [[Double]] = []
    // (App 39) "Next" and "Go to": this place is brought into sight, WITHOUT zooming, and only if it is out of sight.
    // A new key each time he asks.
    var show: [Double] = []
    var showKey = ""
    var showLetter = ""             // (App 40) ... and its number, so the screen can be told which numbers it sits on top of
}

/// A letter standing on the map (or, with no letter, the spray itself).
/// One larvae or pupae mark on the map (Field/Spots.swift): where, its letter and colour, and whether the Hub holds it.
struct MapSpot: Equatable {
    let id: String
    let lat: Double
    let lon: Double
    let letter: String
    let color: String
    let sent: Bool
}

/// The bubble by a source that has new chat (Field/Chat.swift): where, its number, and from how close in it is drawn.
struct MapBubble: Equatable {
    let key: String
    let lat: Double
    let lon: Double
    let words: String
    let wait: Bool            // every line of it is still on this iPad: drawn dashed
    let from: Double
}

final class BubblePin: MKPointAnnotation {
    var words = ""
    var wait = false
    var from = 0.0
}

final class SpotPin: MKPointAnnotation {
    var id = ""
    var letter = ""
    var color = ""
    var sent = false
}

/// A larvae or pupae mark: a round letter held ABOVE the spot on a short stem. Only the pad round the letter takes
/// a tap (a fingertip wide: 40 points). The stem and the spot at its foot do not, so a mark never takes a tap
/// meant for the source it stands on.
final class SpotView: MKAnnotationView {
    static let pad: CGFloat = 40
    static let stem: CGFloat = 18
    var tapped: (() -> Void)?

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: SpotView.pad, height: SpotView.pad + SpotView.stem)
        centerOffset = CGPoint(x: 0, y: -(SpotView.pad + SpotView.stem) / 2)      // its foot stands on the spot
        canShowCallout = false
        displayPriority = .required
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(wasTapped)))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("SpotView is made in code") }

    /// Its letter, its colour, and a dashed ring until the Hub holds it.
    func dress(_ pin: SpotPin) {
        subviews.forEach { $0.removeFromSuperview() }
        layer.sublayers?.filter { $0 is CAShapeLayer }.forEach { $0.removeFromSuperlayer() }
        let line = UIView(frame: CGRect(x: SpotView.pad / 2 - 1.5, y: SpotView.pad - 6, width: 3, height: SpotView.stem + 6))
        line.backgroundColor = UIColor(white: 0.08, alpha: 1)
        line.isUserInteractionEnabled = false
        addSubview(line)
        let size: CGFloat = 30
        let round = UILabel(frame: CGRect(x: (SpotView.pad - size) / 2, y: (SpotView.pad - size) / 2, width: size, height: size))
        round.text = pin.letter
        round.textAlignment = .center
        round.font = .systemFont(ofSize: 18, weight: .heavy)
        round.textColor = UIColor(white: 0.08, alpha: 1)
        round.backgroundColor = HubColor.ui(pin.color, alpha: pin.sent ? 1 : 0.55)
        round.layer.cornerRadius = size / 2
        round.layer.masksToBounds = true
        round.isUserInteractionEnabled = false
        addSubview(round)
        let ring = CAShapeLayer()
        ring.path = UIBezierPath(ovalIn: round.frame.insetBy(dx: 1.5, dy: 1.5)).cgPath
        ring.fillColor = UIColor.clear.cgColor
        ring.strokeColor = UIColor(white: 0.08, alpha: 1).cgColor
        ring.lineWidth = 3
        if !pin.sent { ring.lineDashPattern = [4, 3] }
        layer.addSublayer(ring)
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        CGRect(x: 0, y: 0, width: SpotView.pad, height: SpotView.pad).contains(point)
    }

    @objc private func wasTapped() { tapped?() }
}

/// The outline of a ditch or a field that is waiting for the office (Field/AddSource.swift): its corners in order.
struct MapOutline: Equatable {
    let id: String
    let lats: [Double]
    let lons: [Double]
    let closed: Bool
    let sent: Bool            // the office has it (not sent: his own, still on this iPad)
}

/// A corner of the source he is building.
final class DraftPin: MKPointAnnotation {}

final class MarkPin: MKPointAnnotation {
    var letter = ""
    var color = ""
    var ring = ""       // the day page: the colour of its ring ("": white)
}

// MARK: - The map itself

struct SourceMap: UIViewRepresentable {

    let picture: MapPicture?
    let drawn: Int                  // goes up when the picture or a colour changed
    @Binding var picked: Int?
    let toMe: Int                   // goes up when he asks to go back to where he is
    let swaths: [MapSwath]          // the sprays the app has counted, to draw (App 5)
    let lookAt: MapLook?            // the spray he is being asked about: the map moves to it once
    let ticked: Set<String>         // the letters he has ticked in "What was it at?": ringed green on the map
    let onMark: (String) -> Void    // he tapped a letter on the map, or inside its field
    let onZoom: (Double) -> Void    // tells the screen how close in the map is
    let onHere: (TapPlace) -> Void  // tells the screen where the iPad is (a mark carries it)
    var fit: MapFit? = nil          // places the map is to show all of, once (a day's drains being looked over)
    var spots: [MapSpot] = []       // his larvae and pupae marks
    var bubbles: [MapBubble] = []   // the sources that have new chat
    var outlines: [MapOutline] = [] // the ditches and fields waiting for the office
    var draft = AddDraft()          // the source he is building: its corners so far, or its point
    var onSpot: (String) -> Void = { _ in }                        // he tapped one of them
    var onMiddle: (CLLocationCoordinate2D) -> Void = { _ in }      // tells the screen what place is in the middle of the map
    var held = false                // he is placing or being shown something: the map does not follow the truck meanwhile (Follow.swift)
    var onFollow: (Bool) -> Void = { _ in }                        // tells the screen whether the map is following the truck
    var onMoved: () -> Void = { }                                  // HE moved the map, with a drag or a pinch (never the app's own moves): the day page puts its card away (App 39)
    var onPile: ([String]) -> Void = { _ in }                      // the day page: the numbers that sit on top of each other with the one he tapped or was taken to (App 40; DotWork.crowd)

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
        // He dragged the map: it stops following the truck. (Beside the map's own drag, never in place of it.)
        let drag = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.dragged(_:)))
        drag.delegate = context.coordinator
        map.addGestureRecognizer(drag)
        // (App 39) Two fingers, to zoom: the day page is told of that too. Beside the map's own pinch, never in place of it.
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pinched(_:)))
        pinch.delegate = context.coordinator
        map.addGestureRecognizer(pinch)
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
        if c.spotsDrawn != spots {
            c.drawSpots(spots, on: map)
        }
        if c.bubblesDrawn != bubbles {
            c.drawBubbles(bubbles, on: map)
        }
        if c.outlinesDrawn != outlines {
            c.drawOutlines(outlines, on: map)
        }
        if c.draftDrawn != draft {
            c.drawDraft(draft, on: map)
        }
        if let fit = fit, c.fitted != fit.n {
            c.fitted = fit.n
            c.show(fit, on: map)
        }
        if c.looked != lookAt {
            c.looked = lookAt
            c.ticked = ticked
            c.mark(lookAt, on: map)
        } else if c.ticked != ticked {
            c.ticked = ticked
            c.showTicks(on: map)
        }
        c.raiseDay(on: map)             // (the day page's pieces stay over anything just drawn)
    }

    final class Coordinator: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {

        var owner: SourceMap
        // THE MAP FOLLOWS THE TRUCK (Follow.swift) until he drags it away or it is taken to show him something.
        private var following = true
        private var foundMe = false                       // the iPad's place has been known at least once
        private var putAt: CLLocation?                    // where the map last put him
        var drawn = -1
        var toMe = 0
        var looked: MapLook?
        private var pileZoom: Double?                     // (App 41) how far in the map was when the screen was last told a pile
        private var lastShow = ""                         // the place the map was last asked to bring into sight (MapLook.showKey)
        private var lastFit = ""                          // the look the map last moved to show (MapLook.fitKey)
        var ticked: Set<String> = []
        var ringed: Int?
        var fitted = 0
        var spotsDrawn: [MapSpot] = []
        private var spotPins: [SpotPin] = []
        var bubblesDrawn: [MapBubble] = []
        var outlinesDrawn: [MapOutline] = []
        private var outlineOverlays: [MKOverlay] = []
        var draftDrawn = AddDraft()
        private var draftOverlays: [MKOverlay] = []
        private var draftPins: [DraftPin] = []
        private var bubblePins: [BubblePin] = []
        private var shapes: [MapShape] = []
        private var picture: MapPicture?
        private var sourceOverlays: [MKOverlay] = []
        private var ringOverlays: [MKOverlay] = []
        private var swathOverlays: [MKMultiPolygon] = []
        var swathsDrawn: [MapSwath] = []
        private var dotOverlays: [SourceDotsOverlay] = []      // one for each kind of point; on the map only from close in
        private var dotsShown: Set<String> = []
        private var ringPin: MKPointAnnotation?
        private var markOverlays: [MKOverlay] = []
        private var markPins: [MarkPin] = []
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
            let always = now?.always ?? []
            shapes = (now?.sources ?? []).map { MapShape($0, always: always.contains($0.n)) }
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
                if let at = s.point {
                    let piece = now.always.contains(s.n) ? SourceDotsOverlay.alwaysKind : s.kind
                    dots[piece, default: []].append(SourceDotsOverlay.Dot(at: MKMapPoint(at), kind: s.kind, color: s.color))
                }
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
            // (The points that are always on the map go on last: on top of the others.)
            let last = SourceDotsOverlay.alwaysKind
            for (kind, list) in dots.sorted(by: { ($0.key == last ? 1 : 0, $0.key) < ($1.key == last ? 1 : 0, $1.key) }) {
                dotOverlays.append(SourceDotsOverlay(dots: list, kind: kind))
            }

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
            // (Not when the map has already gone to him and is following him: he is where he wants to look.)
            if !everFit, foundMe, following { everFit = true }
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

        /// The spray he is being asked about, and the sources in the question, each with its letter. The map moves
        /// so that all of them are in the part the answer screen does not cover. Nothing: the marks are taken away.
        func mark(_ look: MapLook?, on map: MKMapView) {
            map.removeOverlays(markOverlays)
            map.removeAnnotations(markPins)
            markOverlays = []
            markPins = []
            guard let look = look else { lastFit = ""; return }
            let middle = CLLocationCoordinate2D(latitude: look.lat, longitude: look.lon)
            guard CLLocationCoordinate2DIsValid(middle) else { return }
            if look.day {
                // A dark sheet over the ground and the district's colours, under everything of the day's.
                // Sized to the day's own work and a little over a mile round it. (A sheet a hundred miles wide was not
                // drawn at all once he had zoomed close in, Dec 27 2026: the ground came back at full strength.)
                let box = Coordinator.veil(round: look.marks.filter { $0.pinned }.map { $0.at }, or: middle)
                var corners = [CLLocationCoordinate2D(latitude: box.south, longitude: box.west), CLLocationCoordinate2D(latitude: box.south, longitude: box.east),
                               CLLocationCoordinate2D(latitude: box.north, longitude: box.east), CLLocationCoordinate2D(latitude: box.north, longitude: box.west)]
                let veil = MKPolygon(coordinates: &corners, count: corners.count)
                veil.title = "veil"
                markOverlays.append(veil)
            }
            for walked in look.paths {
                let line = walked.filter { $0.count == 2 }.map { CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1]) }
                guard line.count >= 2 else { continue }
                let piece = MKPolyline(coordinates: line, count: line.count)
                piece.title = "crumb"
                markOverlays.append(piece)
            }
            for one in look.marks {
                let title = one.style.isEmpty ? "mark" : "mark-" + one.style
                // (a choice on the day page carries two colours, inside then edge: SourceMap.two)
                let colors = one.edge.isEmpty ? one.color : one.color + "|" + one.edge
                if one.closed, one.outline.count >= 3 {
                    let piece = MKPolygon(coordinates: one.outline, count: one.outline.count)
                    piece.title = title; piece.subtitle = colors
                    markOverlays.append(piece)
                } else if one.outline.count >= 2 {
                    let piece = MKPolyline(coordinates: one.outline, count: one.outline.count)
                    piece.title = title; piece.subtitle = colors
                    markOverlays.append(piece)
                }
                guard one.pinned else { continue }
                let pin = MarkPin()
                pin.coordinate = one.at
                pin.letter = one.letter; pin.color = one.color; pin.ring = one.ring
                markPins.append(pin)
            }
            for tie in look.ties {
                let ends = tie.filter { $0.count == 2 }.map { CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1]) }
                guard ends.count == 2 else { continue }
                let piece = MKPolyline(coordinates: ends, count: 2)
                piece.title = "tie"
                markOverlays.append(piece)
            }
            let walked = look.path.filter { $0.count == 2 }.map { CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1]) }
            if walked.count >= 2 {
                let piece = MKPolyline(coordinates: walked, count: walked.count)
                piece.title = "draft"               // (drawn as the source he is building is: dark and dashed)
                markOverlays.append(piece)
            }
            if !look.day {
                let spray = MarkPin()               // (no letter: the spray itself)
                spray.coordinate = middle
                markPins.append(spray)
            }
            map.addOverlays(markOverlays)
            map.addAnnotations(markPins)
            // (App 39) "Next" and "Go to" on the day page: the number he asked for is brought into sight if it is out of
            // sight (off the map, or under the day's card and the strips at the foot). The map is moved, never zoomed.
            if !look.showKey.isEmpty, look.showKey != lastShow, look.show.count >= 2 {
                lastShow = look.showKey
                let at = CLLocationCoordinate2D(latitude: look.show[0], longitude: look.show[1])
                if CLLocationCoordinate2DIsValid(at) {
                    let p = map.convert(at, toPointTo: map)
                    let seen = CGRect(x: 30, y: 60, width: max(1, map.bounds.width - 60), height: max(1, map.bounds.height - 60 - 220))
                    if !seen.contains(p) { map.setCenter(at, animated: true) }
                }
                // (App 40) The screen is told which numbers that one sits on top of: arrived at by "Next" or "Go to", it
                // is in its pile as much as one he tapped. (Told after this pass, as tellFollow is.)
                if !look.showLetter.isEmpty {
                    let numberSpots = look.marks.filter { $0.pinned }.map { (map.convert($0.at, toPointTo: map), $0.letter) }
                    let pile = DotWork.crowd(of: [look.showLetter], spots: numberSpots)
                    let owner = self.owner
                    DispatchQueue.main.async { owner.onPile(pile) }
                }
            }
            // Everything in the question in view: the spray and every letter, and never closer in than about 100 yards across.
            let least = 90 * MKMapPointsPerMeterAtLatitude(look.lat)
            var all = MKMapRect(origin: MKMapPoint(middle), size: MKMapSize(width: 0, height: 0))
            for pin in markPins { all = all.union(MKMapRect(origin: MKMapPoint(pin.coordinate), size: MKMapSize(width: 0, height: 0))) }
            for place in walked { all = all.union(MKMapRect(origin: MKMapPoint(place), size: MKMapSize(width: 0, height: 0))) }
            // He asked for one piece of work: only it and its sources, close in.
            let wanted = look.focus.filter { $0.count >= 2 }.map { CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1]) }.filter { CLLocationCoordinate2DIsValid($0) }
            if let first = wanted.first {
                all = MKMapRect(origin: MKMapPoint(first), size: MKMapSize(width: 0, height: 0))
                for place in wanted { all = all.union(MKMapRect(origin: MKMapPoint(place), size: MKMapSize(width: 0, height: 0))) }
            }
            let grow = max(0, least - all.size.width) / 2, growTall = max(0, least - all.size.height) / 2
            all = all.insetBy(dx: -grow, dy: -growTall)
            // (Under an answer screen, the lower part of the map is covered. The day page's panel takes less.)
            let under = look.day ? 300 : max(0, min(map.bounds.height * 0.6, map.bounds.height - 160))
            let moves = look.fitKey.isEmpty || look.fitKey != lastFit
            lastFit = look.fitKey
            guard moves else { return }
            map.setVisibleMapRect(all, edgePadding: UIEdgeInsets(top: 50, left: 50, bottom: under + 20, right: 50), animated: true)
        }

        /// A ticked letter is ringed green, wide; the others white.
        private func dress(_ view: MKAnnotationView, _ pin: MarkPin) {
            let on = ticked.contains(pin.letter)
            if looked?.day == true { view.backgroundColor = HubColor.ui(pin.color) }       // its colour is what the Hub worked out; the ring is the one he tapped
            view.layer.borderWidth = on ? 5 : 3
            view.layer.borderColor = (on ? UIColor(red: 0, green: 0.9, blue: 0.5, alpha: 1) : UIColor.white).cgColor
            view.transform = on ? CGAffineTransform(scaleX: 1.25, y: 1.25) : .identity
            view.alpha = 1
            if looked?.day == true {
                // THE DAY PAGE, WITH ONE NUMBER PICKED (App 27b): that number is the only bright one, bigger and ringed
                // white (green would say "on a source"); every other number fades back, as the sources do. With none
                // picked, every number is at full strength again: the page is asking for the next tap.
                // (App 39) Ringed red with no amount, violet while it asks "source or route?": it does not look finished.
                view.layer.borderColor = (pin.ring.isEmpty ? UIColor.white : HubColor.ui(pin.ring)).cgColor
                // (App 44) A MISTAKE IS CROSSED OUT in red: it cannot be taken for "done", and its number still reads.
                let cross = view.layer.sublayers?.first { $0.name == "day-cross" }
                if DotWork.dayCrossed(color: pin.color) {
                    if cross == nil {
                        let side = max(view.bounds.width, 34), inset = side * 0.26
                        let path = UIBezierPath()
                        path.move(to: CGPoint(x: inset, y: inset)); path.addLine(to: CGPoint(x: side - inset, y: side - inset))
                        path.move(to: CGPoint(x: side - inset, y: inset)); path.addLine(to: CGPoint(x: inset, y: side - inset))
                        let mark = CAShapeLayer()
                        mark.name = "day-cross"
                        mark.path = path.cgPath
                        mark.strokeColor = HubColor.ui(DotWork.mistakeRing).cgColor
                        mark.fillColor = UIColor.clear.cgColor
                        mark.lineWidth = 3.5
                        mark.lineCap = .round
                        view.layer.addSublayer(mark)
                    }
                } else { cross?.removeFromSuperlayer() }
                view.transform = on ? CGAffineTransform(scaleX: 1.4, y: 1.4) : .identity
                view.alpha = DotWork.dayPinStrength(picked: on, anyPicked: !ticked.isEmpty)
            }
        }

        func showTicks(on map: MKMapView) {
            for pin in markPins where !pin.letter.isEmpty {
                if let view = map.view(for: pin) { dress(view, pin) }
            }
        }

        /// Which letter did he tap? The letter itself (a finger's width round it), or anywhere inside its field.
        static func letter(at point: CGPoint, place: CLLocationCoordinate2D, marks: [MapMark], spots: [CGPoint]) -> String? {
            var best: (String, CGFloat)?
            for (i, mark) in marks.enumerated() where i < spots.count {
                let far = hypot(spots[i].x - point.x, spots[i].y - point.y)
                if far <= 30, best == nil || far < (best?.1 ?? 0) { best = (mark.letter, far) }
            }
            if let best = best { return best.0 }
            return marks.first(where: { $0.closed && inside(place, $0.outline) })?.letter
        }

        /// Which lit source did he tap on the day page? The one his finger is inside; else the one whose edge (or
        /// line, or point) is nearest, within a finger's width. rings: each one's outline on the screen.
        static func source(at point: CGPoint, place: CLLocationCoordinate2D, lit: [MapMark], rings: [[CGPoint]], reach: CGFloat = 34) -> String? {
            if let within = lit.first(where: { $0.closed && inside(place, $0.outline) }) { return within.letter }
            var best: (String, CGFloat)?
            for (i, mark) in lit.enumerated() where i < rings.count {
                let far = DotWork.farFrom(point, rings[i], closed: mark.closed)
                if far <= reach, best == nil || far < (best?.1 ?? 0) { best = (mark.letter, far) }
            }
            return best?.0
        }

        /// The day page's dark sheet: the box round all the day's work, and `margin` degrees more on every side.
        nonisolated static func veil(round places: [CLLocationCoordinate2D], or middle: CLLocationCoordinate2D, margin: Double = 0.02)
            -> (south: Double, west: Double, north: Double, east: Double) {
            let all = places.isEmpty ? [middle] : places
            let lats = all.map { $0.latitude }, lons = all.map { $0.longitude }
            return ((lats.min() ?? 0) - margin, (lons.min() ?? 0) - margin, (lats.max() ?? 0) + margin, (lons.max() ?? 0) + margin)
        }

        /// The two colours a choice on the day page carries, "inside|edge" (one colour: both).
        nonisolated static func two(_ text: String?) -> (inside: String, edge: String) {
            let parts = (text ?? "").split(separator: "|").map(String.init)
            let first = parts.first ?? "#ffffff"
            return (first, parts.count > 1 ? parts[1] : first)
        }

        /// Is a place inside an outline? (A line from the place crosses the outline an odd number of times.)
        static func inside(_ p: CLLocationCoordinate2D, _ ring: [CLLocationCoordinate2D]) -> Bool {
            guard ring.count >= 3 else { return false }
            var odd = false, j = ring.count - 1
            for i in 0..<ring.count {
                let a = ring[i], b = ring[j]
                if (a.latitude > p.latitude) != (b.latitude > p.latitude),
                   p.longitude < (b.longitude - a.longitude) * (p.latitude - a.latitude) / (b.latitude - a.latitude) + a.longitude { odd.toggle() }
                j = i
            }
            return odd
        }

        /// The bubbles: a number by each source that has new chat. A sign only: it takes no tap.
        func drawBubbles(_ now: [MapBubble], on map: MKMapView) {
            map.removeAnnotations(bubblePins)
            bubblesDrawn = now
            bubblePins = now.map { bubble in
                let pin = BubblePin()
                pin.coordinate = CLLocationCoordinate2D(latitude: bubble.lat, longitude: bubble.lon)
                pin.words = bubble.words
                pin.wait = bubble.wait
                pin.from = bubble.from
                return pin
            }
            map.addAnnotations(bubblePins)
            fitBubbles(on: map)
        }

        /// A bubble is on the map only from its kind's own zoom, as on the field page.
        func fitBubbles(on map: MKMapView) {
            guard let zoom = realZoom(of: map) else { return }
            for pin in bubblePins { map.view(for: pin)?.isHidden = zoom < pin.from }
        }

        /// His larvae and pupae marks, each a letter on a stem. On the map at every zoom.
        func drawSpots(_ now: [MapSpot], on map: MKMapView) {
            map.removeAnnotations(spotPins)
            spotsDrawn = now
            spotPins = now.map { spot in
                let pin = SpotPin()
                pin.coordinate = CLLocationCoordinate2D(latitude: spot.lat, longitude: spot.lon)
                pin.id = spot.id
                pin.letter = spot.letter
                pin.color = spot.color
                pin.sent = spot.sent
                return pin
            }
            map.addAnnotations(spotPins)
        }

        /// The ditches and fields waiting for the office: grey, dashed, nearly clear inside. They take no tap of their
        /// own: the "+" on its stem at the first corner does.
        func drawOutlines(_ now: [MapOutline], on map: MKMapView) {
            map.removeOverlays(outlineOverlays)
            outlinesDrawn = now
            var made: [MKOverlay] = []
            for one in now {
                let path = zip(one.lats, one.lons).map { CLLocationCoordinate2D(latitude: $0, longitude: $1) }
                guard path.count >= 2 else { continue }
                if one.closed && path.count >= 3 {
                    let piece = MKPolygon(coordinates: path, count: path.count)
                    piece.title = "waiting"; piece.subtitle = one.sent ? "sent" : ""
                    made.append(piece)
                } else {
                    let piece = MKPolyline(coordinates: path, count: path.count)
                    piece.title = "waiting"; piece.subtitle = one.sent ? "sent" : ""
                    made.append(piece)
                }
            }
            outlineOverlays = made
            map.addOverlays(outlineOverlays)
        }

        /// The source he is building: a dark dashed line through its corners so far, and a dot on each.
        func drawDraft(_ now: AddDraft, on map: MKMapView) {
            map.removeOverlays(draftOverlays)
            map.removeAnnotations(draftPins)
            draftDrawn = now
            draftOverlays = []
            let path = now.points.filter { $0.count == 2 }.map { CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1]) }
            if path.count >= 2 {
                if now.closed && path.count >= 3 {
                    let piece = MKPolygon(coordinates: path, count: path.count)
                    piece.title = "draft"
                    draftOverlays.append(piece)
                } else {
                    let piece = MKPolyline(coordinates: path, count: path.count)
                    piece.title = "draft"
                    draftOverlays.append(piece)
                }
            }
            draftPins = path.map { at in
                let pin = DraftPin()
                pin.coordinate = at
                return pin
            }
            map.addOverlays(draftOverlays)
            map.addAnnotations(draftPins)
        }

        /// Move the map so every one of these places is on it, with room round them (and more at the bottom, where
        /// the words lie over the map).
        func show(_ fit: MapFit, on map: MKMapView) {
            var all = MKMapRect.null
            for (lat, lon) in zip(fit.lats, fit.lons) {
                let p = MKMapPoint(CLLocationCoordinate2D(latitude: lat, longitude: lon))
                all = all.union(MKMapRect(x: p.x, y: p.y, width: 0, height: 0))
            }
            guard !all.isNull else { return }
            // (One place, or places on one spot: about a block of ground round it, not the closest the map can go.)
            let least = 300 * MKMapPointsPerMeterAtLatitude(fit.lats.first ?? 0)
            if all.size.width < least || all.size.height < least {
                all = all.insetBy(dx: -max(0, least - all.size.width) / 2, dy: -max(0, least - all.size.height) / 2)
            }
            map.setVisibleMapRect(all, edgePadding: UIEdgeInsets(top: 70, left: 50, bottom: 190, right: 50), animated: true)
        }

        /// The map stops following the truck: he dragged it, or it went to show him something.
        func away() {
            guard following else { return }
            following = false
            tellFollow()
        }

        /// The screen is told AFTER the map has finished being brought up to date, never in the middle of it
        /// (a screen told in the middle does not hear: the button stayed hollow after "back to me", Dec 26 2026).
        private func tellFollow() {
            let owner = self.owner, now = following
            DispatchQueue.main.async { owner.onFollow(now) }
        }

        @objc func dragged(_ drag: UIPanGestureRecognizer) {
            if drag.state == .began { away(); tellMoved() }
        }
        @objc func pinched(_ pinch: UIPinchGestureRecognizer) {
            if pinch.state == .began { tellMoved() }
        }
        /// (Told after this pass, as tellFollow is: never in the middle of the map being brought up to date.)
        private func tellMoved() {
            let owner = self.owner
            DispatchQueue.main.async { owner.onMoved() }
        }

        func gestureRecognizer(_ one: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

        /// "Back to where I am": the map goes to him, and follows him from here.
        func goToMe(on map: MKMapView) {
            if !following { following = true; tellFollow() }
            guard let at = map.userLocation.location, CLLocationCoordinate2DIsValid(at.coordinate) else { return }
            let here = at.coordinate
            foundMe = true; putAt = at
            // As close as the Hub's map goes for "back to me".
            let scale = pow(2.0, (picture?.meZoom ?? 16) - 20)
            var width = Double(max(map.bounds.width, 1)) / scale
            var height = Double(max(map.bounds.height, 1)) / scale
            // NEVER FURTHER OUT than he already is: closer in than that, the map only slides to him.
            let now = map.visibleMapRect
            if now.size.width > 0, now.size.width < width { width = now.size.width; height = now.size.height }
            let centre = MKMapPoint(here)
            map.setVisibleMapRect(MKMapRect(x: centre.x - width / 2, y: centre.y - height / 2, width: width, height: height), animated: true)
        }

        // ---- taps ----

        @objc func tapped(_ tap: UITapGestureRecognizer) {
            guard let map = tap.view as? MKMapView, let zoom = realZoom(of: map) else { return }
            // A tap on one of his larvae or pupae marks is the mark's own (SpotView), never the source under it.
            // (The mark's own recognizer usually takes the tap first. If this one did, the mark is told from here.)
            if let spot = map.hitTest(tap.location(in: map), with: nil) as? SpotView { spot.tapped?(); return }
            // While a spray is asked about, a tap on the map is about that question: a letter, or nothing.
            if let look = looked, look.day {
                // The day page: a tap on ONE number picks that piece of work. On two at once none is picked: he is shown
                // them as a list and picks one by its own line. EITHER WAY the screen is first told the pile the tap was in
                // (App 40): a tap on the rim of one number of a pile is still a tap in the pile.
                let pins = look.marks.filter { $0.pinned }
                let numberSpots = pins.map { (map.convert($0.at, toPointTo: map), $0.letter) }
                pileZoom = zoom
                switch DotWork.numberTap(at: tap.location(in: map), spots: numberSpots) {
                case .none:
                    // The day page: not on a number. On one of the lit sources, it is where he puts the work he picked.
                    let point = tap.location(in: map)
                    let lit = look.marks.filter { $0.letter.hasPrefix(DotWork.daySourcePrefix) }
                    if let source = Coordinator.source(at: point, place: map.convert(point, toCoordinateFrom: map), lit: lit,
                                                       rings: lit.map { $0.outline.map { map.convert($0, toPointTo: map) } }) { owner.onMark(source) }
                    else if look.day { owner.onMark("") }       // on nothing: he is done with that number, and the page is whole again
                case .one(let number):
                    owner.onPile(DotWork.crowd(of: [number], spots: numberSpots))
                    owner.onMark(number)
                case .tooClose:
                    owner.onPile(DotWork.crowd(of: DotWork.numberHits(at: tap.location(in: map), spots: numberSpots), spots: numberSpots))
                    owner.onMark(DotWork.allTooClose)
                }
                return
            }
            if let look = looked {
                let point = tap.location(in: map)
                let spots = look.marks.map { map.convert($0.at, toPointTo: map) }
                if let letter = Coordinator.letter(at: point, place: map.convert(point, toCoordinateFrom: map), marks: look.marks, spots: spots) { owner.onMark(letter) }
                return
            }
            let at = MKMapPoint(map.convert(tap.location(in: map), toCoordinateFrom: map))
            let scale = Double(map.bounds.width) / map.visibleMapRect.size.width
            let found = MapShape.hit(at, in: shapes, reach: 22.0 / scale, zoom: zoom, showFrom: picture?.showFrom ?? [:])
            owner.picked = found
        }

        // THE DAY PAGE STAYS ON TOP (App 29c, Dec 27 2026). The map draws the district's sources again by itself
        // (new data from the Hub, a zoom that shows or hides small ones), and what is added last is drawn on top:
        // the sources came back over the day page's dark sheet at full strength, seconds after it opened. So each
        // time anything is added to the map while the day page is up, the page's own pieces are put back on top.
        func mapView(_ mapView: MKMapView, didAdd renderers: [MKOverlayRenderer]) { raiseDay(on: mapView) }

        func raiseDay(on map: MKMapView) {
            guard let look = looked, look.day, !markOverlays.isEmpty else { return }
            // A truck's day (App 31a): the dark sheet (the first piece), then its swaths, then the day's sources and lines.
            var mine: [MKOverlay] = markOverlays
            if look.swathsOver && !swathOverlays.isEmpty { mine = [markOverlays[0]] + swathOverlays.map { $0 as MKOverlay } + Array(markOverlays.dropFirst()) }
            guard !Coordinator.onTop(mine.map { ObjectIdentifier($0 as AnyObject) }, of: map.overlays.map { ObjectIdentifier($0 as AnyObject) }) else { return }
            map.removeOverlays(mine)
            map.addOverlays(mine)
        }

        /// Are these the last pieces of all, in this order? (Then they are drawn over everything else.)
        nonisolated static func onTop(_ mine: [ObjectIdentifier], of all: [ObjectIdentifier]) -> Bool {
            mine.count <= all.count && Array(all.suffix(mine.count)) == mine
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
                let color = piece.subtitle ?? ""
                if TapLook.marked(color, tapped: picture?.tappedColor ?? "") {
                    // A field he marked: its own colour, edge and inside. Dashed and nearly clear until the Hub holds the mark.
                    let waits = TapLook.waits(color)
                    r.fillColor = HubColor.ui(TapLook.hex(color), alpha: waits ? 0.15 : 0.55)
                    r.strokeColor = HubColor.ui(TapLook.hex(color))
                    r.lineWidth = 3
                    if waits { r.lineDashPattern = [9, 9] }
                    return r
                }
                r.fillColor = HubColor.ui(color, alpha: CGFloat(picture?.fillOpacity ?? 0.5))
                r.strokeColor = HubColor.ui(picture?.fieldOutline ?? "#ffffff", alpha: 0.8)
                r.lineWidth = 1
                return r
            }
            if let piece = overlay as? MKMultiPolyline {
                let r = MKMultiPolylineRenderer(multiPolyline: piece)
                let color = piece.subtitle ?? ""
                if TapLook.marked(color, tapped: picture?.tappedColor ?? "") {
                    r.strokeColor = HubColor.ui(TapLook.hex(color))
                    r.lineWidth = 5
                    if TapLook.waits(color) { r.lineDashPattern = [9, 9] }
                    return r
                }
                r.strokeColor = HubColor.ui(color, alpha: 0.8)
                r.lineWidth = 4
                return r
            }
            if let piece = overlay as? MKPolygon {
                let r = MKPolygonRenderer(polygon: piece)
                if piece.title == "dim" {
                    r.fillColor = UIColor.black.withAlphaComponent(0.5)
                } else if piece.title == "veil" {
                    r.fillColor = UIColor.black.withAlphaComponent(0.55)
                } else if piece.title == "waiting" {
                    r.strokeColor = HubColor.ui(Adds.color)
                    r.fillColor = HubColor.ui("#e6e9ee", alpha: 0.25)
                    r.lineWidth = 4
                    r.lineDashPattern = piece.subtitle == "sent" ? [8, 6] : [3, 7]
                } else if piece.title == "draft" {
                    r.strokeColor = HubColor.ui(Adds.draftColor)
                    r.fillColor = HubColor.ui(Adds.draftColor, alpha: 0.12)
                    r.lineWidth = 4
                    r.lineDashPattern = [6, 6]
                } else if piece.title == "mark-day" {
                    // The day page: a source of the day, in the colour of what stands on it. Lighter than a question's.
                    r.strokeColor = HubColor.ui(piece.subtitle ?? "#ffffff")
                    r.fillColor = HubColor.ui(piece.subtitle ?? "#ffffff", alpha: 0.14)
                    r.lineWidth = 3
                } else if piece.title == "mark-lit" {
                    // ... one he can tap for the piece of work he picked, that the work touched: bright and filled.
                    let c = Coordinator.two(piece.subtitle)
                    r.strokeColor = HubColor.ui(c.edge)
                    r.fillColor = HubColor.ui(c.inside, alpha: 0.42)
                    r.lineWidth = 6
                } else if piece.title == "mark-near" {
                    // ... and one only close by: outlined, not filled. Still his to tap.
                    r.strokeColor = HubColor.ui(Coordinator.two(piece.subtitle).edge)
                    r.lineWidth = 5
                    r.lineDashPattern = [10, 6]
                } else if piece.title == "mark-fade" {
                    // ... and one that is not in play just now: barely there.
                    r.strokeColor = HubColor.ui(piece.subtitle ?? "#ffffff", alpha: 0.35)
                    r.lineWidth = 1.5
                } else if piece.title == "mark" {
                    // A source in the question: outlined in its letter's colour, over a white line so it shows on any ground.
                    r.strokeColor = HubColor.ui(piece.subtitle ?? "#ffffff")
                    r.fillColor = HubColor.ui(piece.subtitle ?? "#ffffff", alpha: 0.25)
                    r.lineWidth = 5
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
                } else if piece.title == "waiting" {
                    r.strokeColor = HubColor.ui(Adds.color)
                    r.lineWidth = 4
                    r.lineDashPattern = piece.subtitle == "sent" ? [8, 6] : [3, 7]
                } else if piece.title == "draft" {
                    r.strokeColor = HubColor.ui(Adds.draftColor)
                    r.lineWidth = 4
                    r.lineDashPattern = [6, 6]
                } else if piece.title == "mark-day" {
                    r.strokeColor = HubColor.ui(piece.subtitle ?? "#ffffff")
                    r.lineWidth = 4
                } else if piece.title == "mark-lit" {
                    r.strokeColor = HubColor.ui(Coordinator.two(piece.subtitle).inside)
                    r.lineWidth = 8
                } else if piece.title == "mark-near" {
                    r.strokeColor = HubColor.ui(Coordinator.two(piece.subtitle).edge)
                    r.lineWidth = 5
                    r.lineDashPattern = [10, 6]
                } else if piece.title == "mark-fade" {
                    r.strokeColor = HubColor.ui(piece.subtitle ?? "#ffffff", alpha: 0.35)
                    r.lineWidth = 2
                } else if piece.title == "mark" {
                    r.strokeColor = HubColor.ui(piece.subtitle ?? "#ffffff")
                    r.lineWidth = 7
                } else if piece.title == "tie" {
                    // From a number to the source it is on: white, and wide enough to find at a glance.
                    r.strokeColor = HubColor.ui(DotWork.tieColor)
                    r.lineWidth = 4.5
                } else if piece.title == "crumb" {
                    // A path he walked.
                    r.strokeColor = UIColor.white
                    r.lineWidth = 4
                    r.lineDashPattern = [8, 6]
                } else {
                    r.strokeColor = picked
                    r.lineWidth = 6
                }
                return r
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if let bubble = annotation as? BubblePin {
                // Up and to the right of the source, so it never covers it. It takes no tap: a tap there lands on the source.
                let view = MKAnnotationView(annotation: annotation, reuseIdentifier: nil)
                view.canShowCallout = false
                view.isUserInteractionEnabled = false
                let label = UILabel()
                label.text = bubble.words
                label.font = .systemFont(ofSize: 14, weight: .heavy)
                label.textColor = .white
                label.textAlignment = .center
                let width = max(26, label.intrinsicContentSize.width + 12)
                view.frame = CGRect(x: 0, y: 0, width: width, height: 24)
                label.frame = view.bounds
                view.addSubview(label)
                view.backgroundColor = UIColor(red: 0.15, green: 0.39, blue: 0.92, alpha: bubble.wait ? 0.55 : 1)
                view.layer.cornerRadius = 12
                view.layer.borderWidth = 2
                view.layer.borderColor = UIColor.white.cgColor
                view.centerOffset = CGPoint(x: width / 2 + 4, y: -16)
                view.displayPriority = .required
                if let zoom = realZoom(of: mapView) { view.isHidden = zoom < bubble.from }
                return view
            }
            if let spot = annotation as? SpotPin {
                let view = SpotView(annotation: annotation, reuseIdentifier: nil)
                view.dress(spot)
                let id = spot.id
                view.tapped = { [weak self] in self?.owner.onSpot(id) }
                return view
            }
            if annotation is DraftPin {
                // A corner he has put down: a dark dot, ringed white. It takes no tap.
                let view = MKAnnotationView(annotation: annotation, reuseIdentifier: nil)
                view.canShowCallout = false
                view.isUserInteractionEnabled = false
                view.frame = CGRect(x: 0, y: 0, width: 14, height: 14)
                view.layer.cornerRadius = 7
                view.layer.borderWidth = 2
                view.layer.borderColor = UIColor.white.cgColor
                view.backgroundColor = HubColor.ui(Adds.draftColor)
                view.displayPriority = .required
                return view
            }
            if let mark = annotation as? MarkPin {
                let view = MKAnnotationView(annotation: annotation, reuseIdentifier: nil)
                view.canShowCallout = false
                view.isUserInteractionEnabled = false
                if mark.letter.isEmpty {
                    // The spray he is being asked about: a yellow dot with a dark ring.
                    view.frame = CGRect(x: 0, y: 0, width: 22, height: 22)
                    view.layer.cornerRadius = 11
                    view.layer.borderWidth = 4
                    view.layer.borderColor = UIColor.black.cgColor
                    view.backgroundColor = UIColor.yellow
                    view.displayPriority = .required
                    return view
                }
                // A source in the question: its letter, white on its colour, as on its row in the answer screen.
                view.frame = CGRect(x: 0, y: 0, width: 34, height: 34)
                view.layer.cornerRadius = 17
                view.layer.borderWidth = 3
                view.layer.borderColor = UIColor.white.cgColor
                view.backgroundColor = HubColor.ui(mark.color)
                let label = UILabel(frame: view.bounds)
                label.text = mark.letter
                label.textAlignment = .center
                label.textColor = .white
                label.font = .systemFont(ofSize: 19, weight: .heavy)
                view.addSubview(label)
                dress(view, mark)
                view.displayPriority = .required
                view.zPriority = .max
                return view
            }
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

        /// The iPad moved (or was found): the screen is told, so a mark can carry where he stood.
        func mapView(_ mapView: MKMapView, didUpdate userLocation: MKUserLocation) {
            guard let at = userLocation.location else { return }
            let acc = at.horizontalAccuracy
            owner.onHere(TapPlace(lat: at.coordinate.latitude, lon: at.coordinate.longitude, acc: acc >= 0 ? acc : nil))
            // The map follows the truck: it slides, and never zooms (but to go to him the first time he is found).
            guard CLLocationCoordinate2DIsValid(at.coordinate) else { return }
            let feet = putAt.map { at.distance(from: $0) * 3.28084 } ?? 0
            switch Follow.move(following: following, held: owner.held, found: foundMe, feet: feet) {
            case .stay: break
            case .first: goToMe(on: mapView)
            case .slide: putAt = at; mapView.setCenter(at.coordinate, animated: true)
            }
        }

        /// (App 41) THE MAP CAME TO REST CLOSER IN OR FURTHER OUT: which numbers sit on top of each other has changed, so
        /// the pile is asked of the map again, as it is NOW. With a number picked: its pile at this zoom. With none
        /// picked: the list is put away (its next tap makes it afresh). A move with no zoom changes no pile.
        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            guard let look = looked, look.day, let zoom = realZoom(of: mapView) else { return }
            if let was = pileZoom, abs(was - zoom) < 0.02 { return }
            pileZoom = zoom
            let numberSpots = look.marks.filter { $0.pinned }.map { (mapView.convert($0.at, toPointTo: mapView), $0.letter) }
            let picked = numberSpots.map { $0.1 }.filter { ticked.contains($0) }
            let pile = picked.isEmpty ? [] : DotWork.crowd(of: picked, spots: numberSpots)
            let owner = self.owner
            DispatchQueue.main.async { owner.onPile(pile) }
        }

        func mapViewDidChangeVisibleRegion(_ mapView: MKMapView) {
            owner.onMiddle(mapView.centerCoordinate)
            guard let zoom = realZoom(of: mapView) else { return }
            fitDots(on: mapView)
            fitBubbles(on: mapView)
            let owner = self.owner
            DispatchQueue.main.async { owner.onZoom(zoom) }
        }
    }
}
