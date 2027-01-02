// game.h: the rules of Star Turret. Plain C++ without windows, sound or headset, so that it can be played by a test.
//
// World: metres, x right, y up, -z the front; you sit at the origin. Directions are azimuth (to the right) and altitude.
#pragma once
#include "geometry.h"
#include <cstdint>
#include <string>
#include <vector>

static const double kDeg = M_PI / 180;
static inline V3 operator+(V3 a, V3 b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
static inline V3 operator-(V3 a, V3 b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
static inline V3 operator*(V3 a, double k) { return {a.x * k, a.y * k, a.z * k}; }
static inline double dot(V3 a, V3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline V3 cross(V3 a, V3 b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
static inline double len(V3 a) { return sqrt(dot(a, a)); }
static inline V3 unit(V3 a) { double l = len(a); return l > 1e-12 ? a * (1 / l) : V3{0, 0, -1}; }
static inline double angle(V3 a, V3 b) { double c = dot(unit(a), unit(b)); return acos(c > 1 ? 1 : c < -1 ? -1 : c) / kDeg; }
static inline V3 polar(double az, double alt, double r) { return {sin(az * kDeg) * cos(alt * kDeg) * r, sin(alt * kDeg) * r, -cos(az * kDeg) * cos(alt * kDeg) * r}; }

enum Kind { Drone, Rusher, Cruiser, Carrier, Pod };
enum Snd { SndLaser, SndLock, SndMissile, SndBoom, SndBigBoom, SndPing, SndOrb, SndHurt, SndAlarm, SndPulse, SndWave, SndClear, SndOver, SndHot, SndMove, SndPick, SndIncoming, SndCount };
enum State { Title, Play, Paused, Over };
enum { Easy, Normal, Hard };

struct Enemy { int id; Kind kind; V3 pos, vel; double az, alt, alt0, r, rWant, vaz, phase, hp, age, fireIn, flash; int parent, slot, burst, locks; bool dead; };
struct Orb { V3 pos, vel; double age; bool dead; };
struct Bolt { V3 pos, vel; double life, flown; };
struct Missile { V3 pos, vel; int target; double age, wait; };
struct Puff { V3 pos, vel; float color[3]; double size, grow, life, span; int shape; }; // shape: as in render.mm
struct Shard { V3 pos, vel, spin; double size, life; float color[3]; };
struct Event { Snd snd; V3 pos; bool placed; float gain; };               // placed: comes from pos
struct Shake { float strength, sharpness; double length; };

// Held buttons, and what has been pressed since the last step.
struct Input { bool fire = false, lock = false; bool ok = false, pulse = false, menu = false, center = false; int turn = 0, up = 0; };
struct Options { int level = Normal; bool around = true, music = true; };

class Game {
public:
    explicit Game(uint64_t seed = 1) : _rng(seed * 0x9E3779B97F4A7C15ull | 1) {}
    // head: how the head is turned in the room; neck: where the eyes are. Call once a frame.
    void step(double dt, const M3 &head, V3 neck, const Input &in);
    void start(int first = 1);             // a new game
    void pause() { if (state == Play) open(Paused); }
    void say(const std::string &text, double seconds) { note = text; noteFor = seconds; }

    State state = Title;
    Options opt;
    bool quit = false;
    int wave = 0, score = 0, best[3] = {}, chain = 1, kills = 0, pulses = 2;
    double shield = 100, heat = 0, hot = 0, salvo = 0, hurt = 0, pulseAge = 9, chainLeft = 0, time = 0;
    bool newBest = false;
    std::vector<Enemy> enemies; std::vector<Orb> orbs; std::vector<Bolt> bolts; std::vector<Missile> missiles;
    std::vector<Puff> puffs; std::vector<Shard> shards; std::vector<int> locked;
    std::vector<Event> events; std::vector<Shake> shakes; // emptied by whoever plays them
    std::string banner, note; double bannerFor = 0, noteFor = 0;

    M3 view = rotY(0), gun = rotY(0);      // head -> world; gun -> world
    V3 eyes = {0, 0, 0};
    double seat = 0;                       // azimuth the seat is turned to
    double reach = 80;                     // how far away the thing under the sight is
    bool onTarget = false;

    int pick = 0;
    std::vector<std::string> menu() const;
    V3 gaze() const { return apply(view, {0, 0, -1}); }
    double radius(Kind k) const { static const double r[] = {3.3, 2.2, 6.5, 7.0, 3.8}; return r[k]; }
    bool guarded(const Enemy &e) const;    // the carrier, while one of its pods is left
    const Enemy *find(int id) const { for (auto &e : enemies) if (e.id == id && !e.dead) return &e; return nullptr; }
    double sector() const;                 // enemies keep within this many degrees of the front

private:
    uint64_t _rng;
    double _yaw = 0, _gunWait = 0, _coolWait = 0, _lockWait = 0, _spawnIn = 0, _sinceHurt = 99, _lull = 0, _alarm = 0, _since = 0;
    bool _centered = false, _wasLock = false;
    int _side = 0, _ids = 1;
    std::vector<Kind> _queue;

    double rnd() { _rng ^= _rng << 13; _rng ^= _rng >> 7; _rng ^= _rng << 17; return (_rng >> 11) * (1.0 / 9007199254740992.0); }
    double rnd(double a, double b) { return a + (b - a) * rnd(); }
    V3 ball() { V3 v; do v = {rnd(-1, 1), rnd(-1, 1), rnd(-1, 1)}; while (dot(v, v) > 1 || dot(v, v) < 0.01); return v; }
    void play(Snd s, float gain = 1) { events.push_back({s, {0, 0, 0}, false, gain}); }
    void play(Snd s, V3 at, float gain = 1) { events.push_back({s, at, true, gain}); }
    void open(State s) { state = s; pick = 0; _since = 0; locked.clear(); _wasLock = false; }
    void choose(int by);
    void nextWave();
    void spawn(Kind k, int parent = 0, int slot = 0);
    void damage(Enemy &e, double hp, V3 at);
    void kill(Enemy &e);
    void boom(V3 at, double size, const float color[3]);
    void spark(V3 at, int n, double speed, const float color[3]);
    void hit(double hp, V3 from);
    void moveEnemies(double dt);
    void shoot(double dt, const Input &in);
    void fly(double dt);
    void fade(double dt);
};

// Somebody to play the game in tests and pictures: looks at the nearest danger no faster than a person, and shoots.
struct Bot {
    double az = 0, alt = 0, speed = 110, lockFor = 0;
    M3 look(const Game &g, double dt, Input &in);
};
