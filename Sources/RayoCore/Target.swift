import Foundation

public enum Target: String, Codable, CaseIterable, Sendable {
    case people
    case vehicles
    case traffic_lights
    case crossings
    case obstacles
    case doors
    case seats
    case objects
    public func name(spanish: Bool) -> String {
        switch self {
        case .people: spanish ? "Personas en el campo de visión o acercándose" : "People in the field of view or approaching"
        case .vehicles: spanish ? "Autos, colectivos, motocicletas, bicicletas o vehículos en movimiento o detenidos" : "Cars, buses, motorcycles, bicycles or vehicles in motion or stopped"
        case .traffic_lights: spanish ? "Semáforos peatonales o vehiculares con indicación de su estado o color si es visible" : "Pedestrian or traffic signals indicating status or light color if visible"
        case .crossings: spanish ? "Cruces de calle, esquinas, bajadas de cordón, bordes de acera o sendas peatonales" : "Street crossings, corners, curb ramps, sidewalk edges or pedestrian crosswalks"
        case .obstacles: spanish ? "Obstáculos en el paso, baches, pozos, desniveles del suelo, escaleras, postes o ramas bajas" : "Obstacles in the path, potholes, holes, uneven ground, stairs, poles or low branches"
        case .doors: spanish ? "Puertas de acceso, entradas o salidas, y si están abiertas o cerradas" : "Access doors, entrances or exits, and whether they are open or closed"
        case .seats: spanish ? "Asientos, bancos o sillas libres disponibles para sentarse" : "Available seats, benches or chairs to sit down"
        case .objects: spanish ? "Objetos personales o cotidianos (llaves, celular, billetera, bastón, gafas, tazas)" : "Personal or everyday objects (keys, phone, wallet, cane, glasses, cups)"
        }
    }
}

public struct PersonalObject: Codable, Identifiable, Sendable {
    public let id: UUID
    public let name: String
    public let features: String
    public init(name: String, features: String) {
        self.id = UUID()
        self.name = name
        self.features = features
    }
}

public struct AlertProfile: Codable, Sendable {
    public var name: String?
    public var objects: Set<UUID> = []
    public var targets: Set<Target>
    public var custom: String
    public init(_ targets: Set<Target>, custom: String = "") {
        self.targets = targets
        self.custom = custom
    }
    public static let defaults = [
        AlertProfile([.vehicles, .traffic_lights, .people, .crossings, .obstacles]),
        AlertProfile([.doors, .seats, .objects, .obstacles]),
        AlertProfile([.seats, .doors, .people, .vehicles])
    ]

    public func prompt(spanish: Bool, known: [PersonalObject] = []) -> String {
        let selected = known.filter { objects.contains($0.id) }.map { $0.name + " (" + $0.features + ")" }
        let priorities = Target.allCases.filter(targets.contains).map { $0.name(spanish: spanish) } + [custom] + selected
        return """
        Detect only these targets in the current frame:
        \(priorities.joined(separator: "\n"))
        Return only JSON with keys detected (boolean) and announcement (string or null).
        If detected, describe target and relative position in 3-8 words in \(spanish ? "Spanish" : "English").
        Otherwise return detected false and announcement null. Never tell the user to proceed or cross.
        """
    }
}

public struct Detection: Decodable {
    public let detected: Bool
    public let announcement: String?
}
