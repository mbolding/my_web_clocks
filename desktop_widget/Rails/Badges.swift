// Badges — milestones for the journal: how far the cat has gone, the longest journeys, and
// finishing each of the collections. Earned once, kept in the journal, announced with a toast.

import SwiftUI

struct Badge: Identifiable {
    let id: String
    let name: String
    let icon: String
    /// How to earn it, as the journal says it.
    let how: String
    /// Progress so far and the target.
    let progress: (Trip) -> (Double, Double)

    static let all: [Badge] = [
        Badge(id: "km1000", name: "First thousand", icon: "map.fill", how: "Travel 1,000 km") { ($0.saved.km, 1_000) },
        Badge(id: "km10000", name: "Ten thousand", icon: "globe.europe.africa.fill", how: "Travel 10,000 km") { ($0.saved.km, 10_000) },
        Badge(id: "world", name: "Round the world", icon: "globe", how: "Travel 40,075 km, once round the equator") { ($0.saved.km, 40_075) },
        Badge(id: "twice", name: "Twice round", icon: "globe.americas.fill", how: "Travel 80,150 km") { ($0.saved.km, 80_150) },
        Badge(id: "longhaul", name: "Long haul", icon: "airplane", how: "Make one journey of 5,000 km") { ($0.saved.longestTrip, 5_000) },
        Badge(id: "ultra", name: "Ultra long haul", icon: "airplane.circle.fill", how: "Make one journey of 10,000 km") { ($0.saved.longestTrip, 10_000) },
        Badge(id: "connections", name: "Connections", icon: "point.topleft.down.to.point.bottomright.curvepath.fill", how: "Make one journey with three legs") { (Double($0.saved.mostLegs), 3) },
        Badge(id: "railfan", name: "Rail fan", icon: "tram.fill", how: "Take 15 train rides") { (Double($0.saved.trains), 15) },
        Badge(id: "jetsetter", name: "Jet setter", icon: "airplane.departure", how: "Take 15 flights") { (Double($0.saved.flights), 15) },
        Badge(id: "clouds", name: "Dinner in the clouds", icon: "fork.knife.circle.fill", how: "Have dinner on 3 long flights") { (Double($0.saved.dinners), 3) },
        Badge(id: "chilli", name: "Chilli champion", icon: "flame.fill", how: "Taste every dish on the Spice Trail") { (Double($0.hotTasted), Double(Trip.hotTotal)) },
        Badge(id: "sommelier", name: "Sommelier", icon: "wineglass.fill", how: "Try every city's glass") { (Double($0.saved.sipped.count), Double(World.allPours.count)) },
        Badge(id: "gourmet", name: "Gourmet", icon: "fork.knife", how: "Taste every dish") { (Double($0.tastedCount), Double(World.allDishes.count)) },
        Badge(id: "stickers", name: "Full sticker book", icon: "seal.fill", how: "Visit every city") { (Double($0.stickers), Double(World.cities.count)) },
        Badge(id: "friends", name: "Cat whisperer", icon: "pawprint.fill", how: "Make friends with every local cat") { (Double($0.saved.friends.count), Double(World.cities.count)) },
        Badge(id: "keepsakes", name: "Souvenir hunter", icon: "gift.fill", how: "Buy the keepsake from every city's stall") { (Double($0.saved.keepsakes.count), Double(Keepsake.all.count)) },
        Badge(id: "wishes", name: "Wish granter", icon: "heart.fill", how: "Grant every cat's wish") { (Double($0.saved.granted.count), Double(World.cities.count)) },
    ]
}

extension Trip {
    func earned(_ b: Badge) -> Bool { saved.badges.contains(b.id) }

    /// Awards any badge whose target has been reached. The first check on an older save is
    /// quiet, so a journal full of progress doesn't set off a dozen toasts at once.
    func checkBadges() {
        guard saved.started else { return }
        let new = Badge.all.filter { !saved.badges.contains($0.id) && { let p = $0.progress(self); return p.0 >= p.1 }($0) }
        guard !new.isEmpty || !saved.badgesSeeded else { return }
        saved.badges += new.map(\.id)
        if saved.badgesSeeded {
            toasts += new.map(\.id)
            if toastAt == nil { toastAt = clock }
            sounds.play(.arrive)
        }
        saved.badgesSeeded = true
    }

    func tickToasts() {
        if let at = toastAt, clock - at > 4 {
            if !toasts.isEmpty { toasts.removeFirst() }
            toastAt = toasts.isEmpty ? nil : clock
        }
    }
}

/// A medal: a round badge with its symbol, in the accent colour when earned, faded when not.
struct BadgeMedal: View {
    let badge: Badge
    let earned: Bool
    var size = 64.0
    @Environment(\.accent) private var accent

    var body: some View {
        ZStack {
            Circle().fill(earned ? accent : Color.black.opacity(0.06))
            Circle().strokeBorder(earned ? Color.white.opacity(0.85) : Color.black.opacity(0.1), style: StrokeStyle(lineWidth: size * 0.05, dash: earned ? [] : [4, 3]))
                .padding(size * 0.07)
            Image(systemName: badge.icon).font(.system(size: size * 0.38, weight: .bold))
                .foregroundStyle(earned ? Color.white : Paint.ink.opacity(0.25))
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(earned ? 0.2 : 0), radius: 3, y: 2)
    }
}

/// The toast for a newly earned badge, along the top of the window.
struct BadgeToast: View {
    @ObservedObject var trip: Trip
    let scale: Double

    var body: some View {
        if let id = trip.toasts.first, let badge = Badge.all.first(where: { $0.id == id }) {
            HStack(spacing: 12 * scale) {
                BadgeMedal(badge: badge, earned: true, size: 44 * scale)
                VStack(alignment: .leading, spacing: 2 * scale) {
                    Text("New badge: \(badge.name)").font(.system(size: 15 * scale, weight: .heavy, design: .rounded))
                    Text(badge.how).font(.system(size: 12 * scale, design: .rounded)).opacity(0.7)
                }
            }
            .foregroundStyle(Paint.ink)
            .padding(.horizontal, 16 * scale).padding(.vertical, 10 * scale)
            .background(Color(red: 1, green: 0.98, blue: 0.93), in: Capsule())
            .shadow(color: .black.opacity(0.25), radius: 8 * scale, y: 3 * scale)
            .position(x: Stage.size.width / 2 * scale, y: 90 * scale)
            .id(id)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}
