// Kit — what the hangar has done to your machine: six things to improve, three times each, paid
// for in salvage. It fits whatever you go out in, so changing machines loses nothing.

import Foundation

enum Part: Int, CaseIterable {
    case plates, right, left, works, engine, trick

    func name(_ ride: Ride) -> String {
        switch self {
        case .plates: "PLATES"
        case .right: ride.arms[0].name
        case .left: ride.arms[1].name
        case .works: ride.kind.walks ? "COOLING" : "AMMO BELT"
        case .engine: ride.kind.walks ? "LEGS" : "ENGINE"
        case .trick: ride.trickName
        }
    }
    func about(_ ride: Ride) -> String {
        switch self {
        case .plates: "TAKES 14% MORE"
        case .right, .left: "HITS 12% HARDER, LOADS FASTER"
        case .works: ride.kind.walks ? "SHEDS HEAT 16% FASTER" : "20 MORE ROUNDS, FASTER CHANGE"
        case .engine: "8% FASTER, TURNS QUICKER"
        case .trick: ride.trick.burns ? "FUEL LASTS LONGER" : "ONCE MORE ON EACH FIELD"
        }
    }
}

struct Kit {
    static let most = 3, costs = [60, 110, 170]
    private(set) var ranks = [Int](repeating: 0, count: Part.allCases.count)
    var salvage = 0

    subscript(_ part: Part) -> Int { ranks[part.rawValue] }
    /// What the next one costs, or nil once there are no more.
    func cost(_ part: Part) -> Int? { self[part] < Kit.most ? Kit.costs[self[part]] : nil }
    func affords(_ part: Part) -> Bool { cost(part).map { $0 <= salvage } ?? false }
    mutating func buy(_ part: Part) -> Bool {
        guard let cost = cost(part), cost <= salvage else { return false }
        salvage -= cost
        ranks[part.rawValue] += 1
        return true
    }

    private func more(_ part: Part, _ by: Double) -> Double { 1 + by * Double(self[part]) }
    var armour: Double { more(.plates, 0.14) }
    func punch(_ gun: Int) -> Double { more(gun == 0 ? .right : .left, 0.12) }
    func load(_ gun: Int) -> Double { 1 / more(gun == 0 ? .right : .left, 0.07) }
    var cooling: Double { more(.works, 0.16) }
    var belt: Int { 50 + 20 * self[.works] }
    var change: Double { 4 / more(.works, 0.25) }
    var speed: Double { more(.engine, 0.08) }
    var burn: Double { 1 / more(.trick, 0.25) }
    var tricks: Int { self[.trick] }
}
