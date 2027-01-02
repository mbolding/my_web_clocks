// synth.h: every sound of the game, worked out from sines and noise. No files, no recordings.
#pragma once
#include "game.h"
#include <cmath>
#include <cstdint>
#include <functional>
#include <vector>

static const double kRate = 44100;
struct Noisy { uint32_t r = 77777; double operator()() { r ^= r << 13; r ^= r >> 17; r ^= r << 5; return r / 2147483648.0 - 1; } };
static inline std::vector<float> render(double seconds, std::function<double(double)> f)
{
    size_t n = (size_t)(seconds * kRate);
    std::vector<float> v(n);
    for (size_t i = 0; i < n; i++) { double t = i / kRate, end = fmin(1, (seconds - t) / 0.01); v[i] = (float)(tanh(f(t) * fmin(1, t / 0.002)) * end); }
    return v;
}
static inline double tone(double hz, double t) { return sin(2 * M_PI * hz * t); }
// A tone that slides from a to b and gets there at the given speed.
struct Slide { double phase = 0; double operator()(double a, double b, double speed, double t) { phase += 2 * M_PI * (b + (a - b) * exp(-t * speed)) / kRate; return sin(phase); } };
struct Low { double y = 0, z = 0; double operator()(double x, double hz) { double k = 1 - exp(-2 * M_PI * hz / kRate); y += k * (x - y); z += k * (y - z); return z; } };

static inline std::vector<float> sound(Snd s)
{
    Noisy n; Slide a, b; Low l, m;
    auto notes = [](std::vector<double> hz, double gap, double fall, double t) { double y = 0; for (size_t i = 0; i < hz.size(); i++) { double u = t - i * gap; if (u > 0) y += (tone(hz[i], u) + 0.3 * tone(hz[i] * 2, u)) * exp(-u * fall) * fmin(1, u / 0.004); } return y; };
    switch (s) {
    case SndLaser: return render(0.16, [&](double t) { return (a(1500, 260, 26, t) * 0.5 + 0.25 * b(3000, 500, 26, t)) * exp(-t * 20) + n() * 0.12 * exp(-t * 90); });
    case SndLock: return render(0.10, [&](double t) { return (tone(1320, t) + 0.4 * tone(1980, t)) * 0.4 * exp(-t * 28); });
    case SndMissile: return render(0.7, [&](double t) { return l(n(), 500 + 2600 * exp(-t * 4)) * 1.5 * exp(-t * 4.5) + a(90, 260, 5, t) * 0.25 * exp(-t * 5); });
    case SndBoom: return render(0.9, [&](double t) { return l(n(), 200 + 3800 * exp(-t * 9)) * 2.4 * exp(-t * 5) + a(150, 38, 12, t) * 0.9 * exp(-t * 6); });
    case SndBigBoom: return render(2.2, [&](double t) { return l(n(), 120 + 3000 * exp(-t * 3)) * 3.2 * exp(-t * 2) * (1 + 0.5 * tone(11, t)) + a(110, 26, 5, t) * 1.2 * exp(-t * 2.2); });
    case SndPing: return render(0.12, [&](double t) { return (tone(2300, t) + 0.6 * tone(3470, t)) * 0.28 * exp(-t * 45) + n() * 0.2 * exp(-t * 120); });
    case SndOrb: return render(0.4, [&](double t) { return a(420, 130, 9, t) * (0.6 + 0.4 * tone(38, t)) * 0.7 * exp(-t * 8); });
    case SndHurt: return render(0.7, [&](double t) { return m(l(n(), 900) * 4, 1400) * exp(-t * 7) + a(210, 48, 9, t) * exp(-t * 5); });
    case SndAlarm: return render(0.5, [&](double t) { double u = fmod(t, 0.25); return tone(t < 0.25 ? 620 : 500, t) * 0.35 * exp(-u * 7); });
    case SndPulse: return render(1.5, [&](double t) { return a(60, 720, 3, t) * 0.5 * exp(-t * 3) + l(n(), 300 + 2500 * t) * 1.4 * exp(-t * 3) + b(80, 32, 6, t) * 0.7 * exp(-t * 2.5); });
    case SndWave: return render(1.4, [&](double t) { return notes({220, 330, 440}, 0.14, 3.2, t) * 0.34; });
    case SndClear: return render(1.6, [&](double t) { return notes({392, 494, 587, 784}, 0.11, 3, t) * 0.3; });
    case SndOver: return render(2.4, [&](double t) { return notes({392, 330, 262, 165}, 0.32, 1.8, t) * 0.38 + l(n(), 180) * 2 * exp(-t * 2); });
    case SndHot: return render(0.9, [&](double t) { return (n() - l(n(), 2500)) * 0.35 * exp(-t * 4) + tone(180, t) * 0.25 * exp(-t * 10); });
    case SndMove: return render(0.05, [&](double t) { return tone(880, t) * 0.3 * exp(-t * 60); });
    case SndPick: return render(0.25, [&](double t) { return notes({660, 990}, 0.06, 16, t) * 0.35; });
    case SndIncoming: return render(0.8, [&](double t) { return a(300, 900, 2.5, t) * (fmod(t, 0.13) < 0.07 ? 0.5 : 0.08) * exp(-t * 2); });
    default: return std::vector<float>(64);
    }
}

// Eight bars that go round: a slow bass, a soft beat and a few high notes.
static inline std::vector<float> music(int channel)
{
    const double beat = 60 / 104.0, step = beat / 4; const int steps = 256; // sixteen bars: the second eight have the tune
    size_t n = (size_t)(steps * step * kRate);
    std::vector<double> v(n);
    static const double roots[] = {55, 55, 43.654, 43.654, 65.406, 65.406, 48.999, 48.999}, arp[] = {4, 6, 8, 9.514, 12, 9.514, 8, 6};
    auto lay = [&](double at, double secs, auto f) { size_t from = (size_t)(at * kRate), m = (size_t)(secs * kRate); for (size_t i = 0; i < m; i++) v[(from + i) % n] += f(i / kRate) * fmin(1, (secs - i / kRate) / 0.01); }; // what rings on past the end goes on at the start
    for (int s = 0; s < steps; s++) {
        double at = s * step, root = roots[s / 16 % 8]; Noisy noise; noise.r += s * 7919;
        if (s % 16 == 0) lay(at, step * 18, [&](double t) { double y = 0; for (double d : {1.0, 1.5, 2.0, 3.0}) y += sin(2 * M_PI * root * 2 * d * (1 + (channel ? 0.0015 : -0.0015)) * t) / d; return y * 0.055 * fmin(1, t / 0.5) * fmin(1, (step * 18 - t) / 0.4); });
        static const int bass[] = {1, 0, 0, 1, 0, 0, 1, 0, 1, 0, 0, 1, 0, 1, 0, 0};
        if (bass[s % 16]) { Low f; lay(at, step * 1.8, [&, f](double t) mutable { double saw = 2 * fmod(root * t, 1) - 1; return f(saw, 260 + 900 * exp(-t * 14)) * 0.3 * exp(-t * 4) * fmin(1, t / 0.003); });
            // The same notes two octaves up, for speakers too small for the low ones.
            Low g; lay(at, step * 1.8, [&, g](double t) mutable { double saw = 2 * fmod(root * 4 * t, 1) - 1; return g(saw, 500 + 2200 * exp(-t * 18)) * 0.12 * exp(-t * 7) * fmin(1, t / 0.003); }); }
        if (s % 8 == 0) { Slide k; lay(at, 0.25, [&, k](double t) mutable { return k(150, 42, 30, t) * 0.5 * exp(-t * 14); }); }
        if (s % 16 == 8) { Low f; lay(at, 0.2, [&, f](double t) mutable { double x = noise(); return (x - f(x, 900)) * 0.13 * exp(-t * 22); }); }
        if (s % 2 == 0) { Low f; lay(at, 0.05, [&, f](double t) mutable { double x = noise(); return (x - f(x, 6000)) * (s % 4 == 2 ? 0.07 : 0.035) * exp(-t * 90); }); }
        if (s >= 16 && (s * 5) % 8 < 4) { double hz = root * arp[(s * 3 + s / 16) % 8], side = (s % 4 < 2) == (channel == 0) ? 1 : 0.45; lay(at, 0.5, [&](double t) { return (sin(2 * M_PI * hz * t) + 0.25 * sin(4 * M_PI * hz * t)) * 0.09 * side * exp(-t * 8) * fmin(1, t / 0.004); }); }
    }
    // The tune, over A minor, F, C and G: step, note (MIDI), length in steps.
    static const int tune[][3] = {{0, 76, 6}, {6, 74, 2}, {8, 72, 4}, {12, 69, 4}, {16, 71, 4}, {20, 72, 4}, {24, 74, 8}, {32, 72, 6}, {38, 71, 2}, {40, 69, 4}, {44, 65, 4}, {48, 67, 4}, {52, 69, 12},
        {64, 79, 6}, {70, 76, 2}, {72, 72, 4}, {76, 76, 4}, {80, 74, 4}, {84, 72, 4}, {88, 67, 8}, {96, 71, 6}, {102, 72, 2}, {104, 74, 4}, {108, 79, 4}, {112, 74, 14}};
    for (auto &k : tune) {
        double hz = 440 * pow(2, (k[1] - 69) / 12.0), len = k[2] * step; Low f;
        auto note = [=](double t) mutable { double w = hz * t + 0.003 * sin(2 * M_PI * 5.2 * t) * fmin(1, t / 0.4) * hz / 33, a = 2 * fmod(w * (channel ? 1.002 : 0.998), 1) - 1, b = sin(2 * M_PI * w);
            return f(a * 0.5 + b, 1500 + 1500 * exp(-t * 6)) * fmin(1, t / 0.012) * (0.55 + 0.45 * exp(-t * 3)) * fmin(1, fmax(0, len - t) / 0.06); };
        lay((128 + k[0]) * step, len, [&](double t) { return note(t) * 0.15; });
        auto echo = note; lay((131 + k[0]) * step, len, [&](double t) { return echo(t) * (channel ? 0.05 : 0.025); });
    }
    std::vector<float> out(n);
    for (size_t i = 0; i < n; i++) out[i] = (float)tanh(v[i] * 1.1);
    return out;
}
