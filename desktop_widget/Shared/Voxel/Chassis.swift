// Chassis — how a tank moves on its two treads and sits on the ground, and how high to point a
// gun for a shell to come down in the right place. It uses only Foundation.

import Foundation

class Chassis {
    /// Half its length and width, and its height.
    let body: Vec
    var at: Point
    var z = 0.0
    var heading: Double
    /// How fast each tread is going, metres a second.
    var left = 0.0, right = 0.0
    /// How it sits on the ground: nose up, and right side down.
    var pitch = 0.0, roll = 0.0

    init(_ body: Vec, at: Point, heading: Double) { (self.body, self.at, self.heading) = (body, at, heading) }

    var forward: Point { headed(heading) }
    var speed: Double { (left + right) / 2 }
    var velocity: Point { forward * speed }

    /// One stick's worth of treads: ahead with y, round with x.
    static func mixed(_ x: Double, _ y: Double) -> (Double, Double) {
        let bend = x * abs(x) * 0.35 + x * 0.35
        return (clamp(y + bend, -1, 1), clamp(y - bend, -1, 1))
    }

    /// The climb needed to land a shell that far off and that much higher, or nil if it's out of reach.
    static func climb(_ far: Double, _ up: Double, _ speed: Double, _ gravity: Double) -> Double? {
        let v = speed * speed, g = gravity, inside = v * v - g * (g * far * far + 2 * up * v)
        guard inside >= 0, far > 0.1 else { return nil }
        return atan((v - inside.squareRoot()) / (g * far))
    }

    /// Moves on two treads, each heading for its wanted speed (-1 to 1 of the tank's best).
    func roll(_ wantLeft: Double, _ wantRight: Double, best: Double, spin: Double, _ dt: Double, on land: Land) {
        func toward(_ now: Double, _ want: Double) -> Double {
            let aim = want * best * (want < 0 ? 0.65 : 1)
            // Quicker to stop than to start.
            let rate = (abs(aim) < abs(now) || aim * now < 0 ? 24.0 : 11.0) * dt
            return now + clamp(aim - now, -rate, rate)
        }
        left = toward(left, wantLeft)
        right = toward(right, wantRight)
        heading = turn(heading + (left - right) / (2 * best) * spin * dt)
        let way = forward, going = speed
        // Uphill is slow, and a bank is too steep to climb.
        let rise = (land.height(at + way * (going < 0 ? -3 : 3)) - land.height(at)) / 3
        let grip = rise > 0 ? max(0, 1 - rise * 0.95) : min(1.25, 1 - rise * 0.35)
        at += way * (going * grip * dt)
        at = Point(x: at.x - 1024 * (at.x / 1024).rounded(.down), y: at.y - 1024 * (at.y / 1024).rounded(.down))
        settle(dt, on: land)
    }

    func settle(_ dt: Double, on land: Land) {
        let f = forward, r = Point(x: f.y, y: -f.x), l = body.x * 0.8, w = body.y * 0.8
        let front = land.height(at + f * l), back = land.height(at + f * -l)
        let starboard = land.height(at + r * w), port = land.height(at + r * -w)
        let pull = min(1, dt * 9)
        pitch += (atan2(front - back, 2 * l) - pitch) * pull
        roll += (atan2(port - starboard, 2 * w) - roll) * pull
        z += (max((front + back) / 2, (port + starboard) / 2, land.height(at) - 0.3) - z) * min(1, dt * 14)
    }
}

extension Point {
    func along(_ other: Point) -> Double { x * other.x + y * other.y }
}
