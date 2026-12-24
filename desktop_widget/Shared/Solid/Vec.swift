// Vec — places and directions in three dimensions, and the sums done with them. It uses only
// Foundation.

import Foundation

typealias Vec = SIMD3<Double>

@inline(__always) func dot(_ a: Vec, _ b: Vec) -> Double { a.x * b.x + a.y * b.y + a.z * b.z }
@inline(__always) func cross(_ a: Vec, _ b: Vec) -> Vec {
    Vec(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}
func size(_ a: Vec) -> Double { dot(a, a).squareRoot() }
func unit(_ a: Vec) -> Vec { let l = size(a); return l > 0 ? a / l : a }
@inline(__always) func ink(_ c: Vec) -> Ink { ink(c.x, c.y, c.z) }
@inline(__always) func blend(_ a: Vec, _ b: Vec, _ t: Double) -> Vec { a + (b - a) * max(0, min(1, t)) }
func clamp(_ v: Double, _ low: Double, _ high: Double) -> Double { max(low, min(high, v)) }
/// From 0 to 1 as `v` goes from `a` to `b`, easing at both ends.
@inline(__always) func ease(_ a: Double, _ b: Double, _ v: Double) -> Double {
    let t = max(0, min(1, (v - a) / (b - a)))
    return t * t * (3 - 2 * t)
}
