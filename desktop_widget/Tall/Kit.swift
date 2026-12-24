// Kit — what the hangar has done to your machine: six things to improve, a few times each, paid
// for in salvage, and taken back for the same price until you leave. It fits whatever you go out in,
// so changing machines loses nothing.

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
    /// How many times it can be done. More speed than this would be more than anyone could steer.
    var most: Int { self == .engine || self == .trick ? 3 : 5 }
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
    static let costs = [60, 110, 170, 240, 320]
    private(set) var ranks = [Int](repeating: 0, count: Part.allCases.count)
    /// What was already fitted on coming in, which is there to stay.
    private(set) var settled = [Int](repeating: 0, count: Part.allCases.count)
    var salvage = 0

    subscript(_ part: Part) -> Int { ranks[part.rawValue] }
    /// What the next one costs, or nil once there are no more.
    func cost(_ part: Part) -> Int? { self[part] < part.most ? Kit.costs[self[part]] : nil }
    func affords(_ part: Part) -> Bool { cost(part).map { $0 <= salvage } ?? false }
    mutating func buy(_ part: Part) -> Bool {
        guard let cost = cost(part), cost <= salvage else { return false }
        salvage -= cost
        ranks[part.rawValue] += 1
        return true
    }

    /// Everything fitted so far is for keeps.
    mutating func settle() { settled = ranks }
    func undoes(_ part: Part) -> Bool { self[part] > settled[part.rawValue] }
    /// Takes back the last of a part bought on this visit, for what it cost.
    mutating func undo(_ part: Part) -> Bool {
        guard undoes(part) else { return false }
        ranks[part.rawValue] -= 1
        salvage += Kit.costs[self[part]]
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
