#include "game.h"
#include <algorithm>
using std::max; using std::min;

static const float kOrange[3] = {1.0f, 0.45f, 0.12f}, kRed[3] = {1.0f, 0.16f, 0.10f}, kCyan[3] = {0.25f, 0.85f, 1.0f}, kGold[3] = {1.0f, 0.8f, 0.3f}, kViolet[3] = {0.75f, 0.35f, 1.0f};
static const double kBoltSpeed = 260;
static const char *const kLevels[] = {"Easy", "Normal", "Hard"};

std::vector<std::string> Game::menu() const
{
    std::string level = std::string("Difficulty: ") + kLevels[opt.level], around = std::string("Enemies: ") + (opt.around ? "all around" : "in front only"), music = std::string("Music: ") + (opt.music ? "on" : "off");
    if (state == Title) return {"Play", level, around, music, "Quit"};
    if (state == Paused) return {"Continue", around, music, "End this game", "Quit"};
    if (state == Over) return {"Play again", level, around, "Quit"};
    return {};
}

// by: -1 and 1 change a line, 0 picks it.
void Game::choose(int by)
{
    std::string line = menu()[pick];
    if (line.rfind("Difficulty", 0) == 0) { opt.level = by ? min(2, max(0, opt.level + by)) : (opt.level + 1) % 3; play(SndMove); return; }
    if (line.rfind("Enemies", 0) == 0) { opt.around = !opt.around; play(SndMove); return; }
    if (line.rfind("Music", 0) == 0) { opt.music = !opt.music; play(SndMove); return; }
    if (by) return;
    play(SndPick);
    if (line == "Play" || line == "Play again") start();
    else if (line == "Continue") state = Play;
    else if (line == "End this game") { enemies.clear(); orbs.clear(); bolts.clear(); missiles.clear(); open(Title); }
    else quit = true;
}

void Game::start(int first)
{
    enemies.clear(); orbs.clear(); bolts.clear(); missiles.clear(); _queue.clear();
    score = kills = 0; wave = first - 1; chain = 1; pulses = 2; shield = 100;
    heat = hot = salvo = hurt = chainLeft = 0; pulseAge = 9; _sinceHurt = 99; newBest = false;
    open(Play);
    nextWave();
}

double Game::sector() const { return opt.around ? min(180.0, 55.0 + 45.0 * (wave - 1)) : 65; }

void Game::nextWave()
{
    wave++;
    auto add = [&](Kind k, int n) { for (int i = 0; i < n; i++) _queue.push_back(k); };
    add(Drone, min(3 + wave, 13));
    if (wave >= 2) add(Rusher, min(wave, 10));
    if (wave >= 4 && wave % 5) add(Cruiser, min(1 + wave / 6, 3));
    for (size_t i = _queue.size(); i > 1; i--) std::swap(_queue[i - 1], _queue[(size_t)(rnd() * i)]);
    if (wave % 5 == 0) _queue.insert(_queue.begin(), Carrier);
    _spawnIn = 2.2; _lull = 0;
    banner = wave % 5 ? "Wave " + std::to_string(wave) : "Wave " + std::to_string(wave) + ": carrier";
    bannerFor = 2.6;
    play(SndWave);
}

void Game::spawn(Kind k, int parent, int slot)
{
    static const double hp[] = {3, 2, 26, 70, 12};
    Enemy e = {};
    e.id = _ids++; e.kind = k; e.parent = parent; e.slot = slot; e.hp = hp[k];
    double s = sector();
    e.az = k == Carrier ? rnd(-25, 25) : rnd(-s, s);
    e.alt0 = e.alt = k == Carrier ? 14 : k == Cruiser ? rnd(2, 24) : rnd(-8, 32);
    e.r = k == Rusher ? 150 : k == Carrier ? 260 : 190;
    e.rWant = k == Cruiser ? rnd(80, 95) : k == Carrier ? 125 : rnd(32, 56);
    double quick = min(1.7, 1 + 0.06 * wave) * (opt.level == Easy ? 0.8 : opt.level == Hard ? 1.2 : 1);
    e.vaz = (rnd() < 0.5 ? -1 : 1) * (k == Drone ? rnd(6, 13) * quick : k == Cruiser ? 2.5 : 1.5);
    e.phase = rnd(0, 6.28);
    e.fireIn = rnd(2, 4.5);
    e.pos = polar(e.az, e.alt, e.r);
    enemies.push_back(e);
    int id = e.id;
    if (k == Carrier) for (int i = 0; i < 4; i++) spawn(Pod, id, i);
    if (k == Rusher) play(SndIncoming, e.pos);
}

bool Game::guarded(const Enemy &e) const
{
    if (e.kind != Carrier) return false;
    for (auto &p : enemies) if (p.kind == Pod && p.parent == e.id && !p.dead) return true;
    return false;
}

void Game::spark(V3 at, int n, double speed, const float c[3])
{
    for (int i = 0; i < n && puffs.size() < 700; i++) {
        double life = rnd(0.25, 0.8);
        puffs.push_back({at, ball() * speed, {c[0], c[1], c[2]}, rnd(0.10, 0.25), 0, life, life, 1});
    }
}
void Game::boom(V3 at, double size, const float c[3])
{
    puffs.push_back({at, {0, 0, 0}, {1, 0.85f, 0.6f}, size * 1.1, size * 2, 0.16, 0.16, 0});
    puffs.push_back({at, {0, 0, 0}, {c[0] * 0.8f, c[1] * 0.8f, c[2] * 0.8f}, size * 0.9, size * 1.6, 0.55, 0.55, 0});
    puffs.push_back({at, {0, 0, 0}, {c[0] * 0.5f, c[1] * 0.5f, c[2] * 0.5f}, size * 0.4, size * 5, 0.6, 0.6, 2});
    spark(at, 10 + (int)(size * 2), 7 + size * 3, c);
    for (int i = 0; i < 4 + (int)size && shards.size() < 120; i++) shards.push_back({at + ball() * (size * 0.4), ball() * (5 + size * 2), ball() * 9, size * rnd(0.10, 0.24), rnd(0.9, 2.0), {c[0], c[1], c[2]}});
}

void Game::damage(Enemy &e, double hp, V3 at)
{
    if (e.dead) return;
    if (guarded(e)) { spark(at, 4, 8, kViolet); play(SndPing, at, 0.5f); return; }
    e.hp -= hp; e.flash = 1;
    spark(at, 3, 9, kGold);
    if (e.hp <= 0) kill(e); else play(SndPing, at, 0.8f);
}

void Game::kill(Enemy &e)
{
    static const int worth[] = {100, 150, 800, 5000, 300};
    static const double size[] = {2.6, 2.2, 8, 17, 4};
    e.dead = true; kills++;
    score += worth[e.kind] * chain;
    chain = min(8, chain + 1); chainLeft = 4;
    boom(e.pos, size[e.kind], e.kind == Rusher ? kRed : e.kind == Pod || e.kind == Carrier ? kViolet : kOrange);
    bool big = e.kind == Cruiser || e.kind == Carrier;
    play(big ? SndBigBoom : SndBoom, e.pos);
    shakes.push_back(big ? Shake{0.8f, 0.2f, 0.5} : Shake{0.45f, 0.4f, 0.12});
    if (e.kind == Carrier) { pulses = min(3, pulses + 1); say("Carrier destroyed", 3); }
}

void Game::hit(double hp, V3 from)
{
    shield -= hp * (opt.level == Easy ? 0.6 : opt.level == Hard ? 1.35 : 1);
    hurt = 1; _sinceHurt = 0; chain = 1; chainLeft = 0;
    play(SndHurt, from);
    shakes.push_back({1.0f, 0.5f, 0.3});
    if (shield > 0) return;
    shield = 0;
    play(SndOver);
    newBest = score > best[opt.level];
    best[opt.level] = max(best[opt.level], score);
    open(Over);
}

void Game::moveEnemies(double dt)
{
    double s = sector(), calm = (opt.level == Easy ? 1.5 : opt.level == Hard ? 0.75 : 1) * max(1.0, 2.7 - 0.45 * wave); // the first waves are for finding your way
    size_t n = enemies.size(); // the carrier adds to the list: nothing below may keep a reference across spawn()
    for (size_t i = 0; i < n; i++) {
        Enemy &e = enemies[i];
        if (e.dead) continue;
        V3 was = e.pos;
        e.age += dt; e.flash = max(0.0, e.flash - dt * 7);
        if (e.kind == Pod) {
            const Enemy *p = find(e.parent);
            if (!p) { kill(e); continue; }
            V3 f = unit(p->pos), r = unit(cross(f, {0, 1, 0})), u = cross(r, f);
            double a = p->age * 0.35 + e.slot * M_PI / 2;
            e.pos = p->pos + r * (cos(a) * 18) + u * (sin(a) * 18);
        } else if (e.kind == Rusher) {
            e.r -= (opt.level == Easy ? 11 : 15) * min(1.6, 1 + 0.05 * wave) * dt;
            double w = 7 * min(1.0, e.r / 60);
            e.pos = polar(e.az + w * sin(e.age * 2.1 + e.phase), e.alt0 + w * cos(e.age * 2.1 + e.phase), e.r);
            if (e.r < 3) {
                e.dead = true;
                boom(e.pos, 1.2, kRed);
                hit(18, e.pos);
                if (state != Play) return;
                continue;
            }
        } else {
            e.r += (e.rWant - e.r) * min(1.0, dt * 0.9);
            e.az += e.vaz * dt;
            if (s < 180 && fabs(e.az) > s) { e.az = e.az > 0 ? s : -s; e.vaz = e.az > 0 ? -fabs(e.vaz) : fabs(e.vaz); }
            if (e.kind == Carrier && fabs(e.az) > 30) e.vaz = e.az > 0 ? -fabs(e.vaz) : fabs(e.vaz);
            double sway = e.kind == Drone ? 9 : 2;
            e.alt = e.alt0 + sway * sin(e.age * 0.8 + e.phase);
            e.pos = polar(e.az, e.alt, e.r + (e.kind == Drone ? 7 * sin(e.age * 0.6 + e.phase) : 0));
        }
        if (dt > 0) e.vel = (e.pos - was) * (1 / dt);
        if (e.kind == Rusher || e.age < 2) continue;
        // What you are not looking at shoots half as often.
        e.fireIn -= dt / calm * (angle(gaze(), e.pos) > 70 ? 0.5 : 1);
        if (e.fireIn > 0) continue;
        if (e.kind == Carrier) {
            e.fireIn = 6.5;
            int drones = 0;
            for (auto &d : enemies) drones += d.kind == Drone && !d.dead;
            if (drones < 4) { double az = e.az, alt = e.alt; spawn(Drone); Enemy &d = enemies.back(); d.az = az; d.alt0 = alt; d.r = 118; d.pos = polar(az, alt, 118); }
            continue;
        }
        if ((int)orbs.size() >= 4 + wave) { e.fireIn = 0.5; continue; }
        V3 to = unit(eyes - e.pos);
        orbs.push_back({e.pos + to * 2.5, to * (min(27.0, 15 + 0.8 * wave) * (opt.level == Easy ? 0.8 : 1)), 0, false});
        play(SndOrb, e.pos);
        if (e.kind == Cruiser && ++e.burst % 4) e.fireIn = 0.35;
        else e.fireIn = e.kind == Cruiser ? 4 : rnd(3.2, 6) * max(0.55, 1 - 0.035 * wave);
    }
}

void Game::shoot(double dt, const Input &in)
{
    V3 g = gaze();
    // What the sight rests on, with some help: heads wobble. Ships come before shots.
    V3 aim = eyes + g * 90;
    double bestAngle = 99, want = 90;
    auto consider = [&](V3 pos, V3 vel, double size, double late) {
        V3 d = pos - eyes;
        double r = len(d), off = angle(g, d) - atan(size / r) / kDeg;
        if (off > 2.2 || off + late > bestAngle) return;
        bestAngle = off + late; want = r;
        aim = pos + vel * (r / kBoltSpeed);
    };
    for (auto &e : enemies) if (!e.dead) consider(e.pos, e.vel, radius(e.kind), guarded(e) ? 4 : 0);
    for (auto &o : orbs) consider(o.pos, o.vel, 0.6, 1.5);
    onTarget = bestAngle < 90;
    reach += (want - reach) * min(1.0, dt * 14);

    _gunWait -= dt; _coolWait -= dt;
    if (hot > 0) { hot -= dt; heat = max(0.0, hot / 1.6); }
    else if (_coolWait <= 0) heat = max(0.0, heat - dt * 0.55);
    if (in.fire && hot <= 0 && _gunWait <= 0) {
        _gunWait = max(0.0, _gunWait + 0.1); _coolWait = 0.2; _side = !_side;
        V3 m = apply(gun, {_side ? 0.55 : -0.55, -0.50, -2.3});
        bolts.push_back({m, unit(aim - m) * kBoltSpeed, 1.1, 0});
        puffs.push_back({m, {0, 0, 0}, {0.12f, 0.42f, 0.5f}, 0.10, 0.5, 0.05, 0.05, 0});
        play(SndLaser, 0.55f);
        shakes.push_back({0.16f, 0.7f, 0.04});
        heat += 0.027;
        if (heat >= 1) { heat = 1; hot = 1.6; play(SndHot); }
    }

    // Missiles: hold, look at as many as you like, let go.
    locked.erase(std::remove_if(locked.begin(), locked.end(), [&](int id) { return !find(id); }), locked.end());
    salvo = max(0.0, salvo - dt); _lockWait -= dt;
    if (in.lock && salvo <= 0) {
        for (auto &e : enemies) {
            if (_lockWait > 0 || locked.size() >= 8) break;
            if (e.dead || guarded(e) || angle(g, e.pos - eyes) - atan(radius(e.kind) / len(e.pos)) / kDeg > 3.5) continue;
            int have = (int)std::count(locked.begin(), locked.end(), e.id);
            if (have * 4 >= e.hp) continue;
            locked.push_back(e.id);
            _lockWait = have ? 0.18 : 0.05;
            play(SndLock, 0.5f + 0.06f * locked.size());
            shakes.push_back({0.25f, 1.0f, 0.03});
        }
    } else if (_wasLock && !in.lock && !locked.empty()) {
        for (size_t i = 0; i < locked.size(); i++)
            missiles.push_back({apply(gun, {i % 2 ? 0.9 : -0.9, -0.5, -0.8}), apply(gun, unit({(i % 2 ? 1 : -1) * rnd(0.3, 0.9), rnd(0.2, 1.0), -1})) * 38, locked[i], 0, i * 0.07});
        locked.clear(); salvo = 2.5;
    }
    _wasLock = in.lock;

    if (in.pulse && pulses > 0 && pulseAge > 1.2) {
        pulses--; pulseAge = 0;
        play(SndPulse); shakes.push_back({0.9f, 0.1f, 0.6});
        for (auto &o : orbs) { o.dead = true; spark(o.pos, 4, 6, kCyan); score += 10; }
        for (auto &e : enemies) if (!e.dead && len(e.pos) < 110) damage(e, 6, e.pos);
    }
}

// How near the straight way from a to b comes to c.
static double passes(V3 a, V3 b, V3 c)
{
    V3 d = b - a;
    double l = dot(d, d), t = l > 0 ? dot(c - a, d) / l : 0;
    return len(a + d * min(1.0, max(0.0, t)) - c);
}

void Game::fly(double dt)
{
    for (auto &b : bolts) {
        V3 to = b.pos + b.vel * dt;
        double first = 1e9; Enemy *hitE = nullptr; Orb *hitO = nullptr;
        for (auto &e : enemies) if (!e.dead && len(e.pos) < first && passes(b.pos, to, e.pos) < radius(e.kind)) { first = len(e.pos); hitE = &e; }
        for (auto &o : orbs) if (!o.dead && len(o.pos) < first && passes(b.pos, to, o.pos) < 1.1) { first = len(o.pos); hitO = &o; hitE = nullptr; }
        b.pos = to; b.life -= dt; b.flown += len(b.vel) * dt;
        if (hitO) { hitO->dead = true; score += 10; spark(hitO->pos, 6, 7, kRed); play(SndPing, hitO->pos); }
        if (hitE) damage(*hitE, 1, hitE->pos - unit(hitE->pos) * (radius(hitE->kind) * 0.7));
        if (hitO || hitE) b.life = 0;
    }
    for (auto &m : missiles) {
        if (m.wait > 0) { m.wait -= dt; if (m.wait <= 0) play(SndMissile, 0.6f); continue; }
        m.age += dt;
        const Enemy *t = find(m.target);
        if (!t) { // its target is gone: take the nearest other one
            double near = 1e9;
            for (auto &e : enemies) if (!e.dead && !guarded(e) && len(e.pos - m.pos) < near) { near = len(e.pos - m.pos); t = &e; }
            if (t) m.target = t->id;
        }
        if (t) {
            double speed = 38 + 60 * min(1.5, m.age), turn = min(1.0, dt * (1.5 + 9 * m.age));
            m.vel = unit(unit(m.vel) * (1 - turn) + unit(t->pos - m.pos) * turn) * speed;
        }
        V3 to = m.pos + m.vel * dt;
        if (puffs.size() < 600) puffs.push_back({m.pos, {0, 0, 0}, {0.55f, 0.35f, 0.12f}, 0.22, 0.5, 0.35, 0.35, 0});
        if (t && passes(m.pos, to, t->pos) < radius(t->kind) + 0.8) { for (auto &e : enemies) if (e.id == m.target) { damage(e, 4, to); break; } m.age = 99; }
        m.pos = to;
    }
    for (auto &o : orbs) {
        o.age += dt;
        V3 to = o.pos + o.vel * dt;
        if (!o.dead && passes(o.pos, to, eyes) < 0.9) { o.dead = true; hit(9, o.pos); if (state != Play) return; }
        o.pos = to;
        if (o.age > 25) o.dead = true;
    }
    auto drop = [](auto &v, auto gone) { v.erase(std::remove_if(v.begin(), v.end(), gone), v.end()); };
    drop(bolts, [](const Bolt &b) { return b.life <= 0; });
    drop(missiles, [](const Missile &m) { return m.age > 6; });
    drop(orbs, [](const Orb &o) { return o.dead; });
    drop(enemies, [](const Enemy &e) { return e.dead; });
}

void Game::fade(double dt)
{
    for (auto &p : puffs) { p.pos = p.pos + p.vel * dt; p.size += p.grow * dt; p.life -= dt; }
    for (auto &s : shards) { s.pos = s.pos + s.vel * dt; s.life -= dt; }
    puffs.erase(std::remove_if(puffs.begin(), puffs.end(), [](const Puff &p) { return p.life <= 0; }), puffs.end());
    shards.erase(std::remove_if(shards.begin(), shards.end(), [](const Shard &s) { return s.life <= 0; }), shards.end());
}

void Game::step(double dt, const M3 &head, V3 neck, const Input &in)
{
    dt = min(0.05, max(0.0, dt));
    time += dt; _since += dt;
    if (!_centered || in.center) {
        V3 f = apply(head, {0, 0, -1});
        if (fabs(f.y) > 0.9) f = apply(head, {0, f.y > 0 ? -1.0 : 1.0, 0}); // looking at the ceiling: go by the top of the head
        _yaw = atan2(f.x, -f.z); seat = 0;
        if (_centered) play(SndPick);
        _centered = true;
    }
    if (state == Play && in.turn) { seat += 30 * in.turn; play(SndMove); }
    M3 room = rotY(_yaw - seat * kDeg);
    view = mul(room, head);
    eyes = apply(room, neck);
    // The guns follow the head a little late, level with it.
    V3 want = gaze(), have = apply(gun, {0, 0, -1}), f = unit(have + (want - have) * min(1.0, dt * 16));
    V3 up = apply(view, {0, 1, 0}), r = unit(cross(f, up)), u = cross(r, f);
    gun = {{r.x, u.x, -f.x, r.y, u.y, -f.y, r.z, u.z, -f.z}};

    bannerFor = max(0.0, bannerFor - dt); noteFor = max(0.0, noteFor - dt); hurt = max(0.0, hurt - dt * 1.8); pulseAge += dt;
    if (state != Play) {
        if (state != Paused) { fade(dt); }
        if (in.menu && state == Paused) { state = Play; play(SndPick); return; }
        if (_since < (state == Over ? 1.5 : 0.25)) return; // the button that was firing must not start a new game
        int n = (int)menu().size();
        if (in.up) { pick = min(n - 1, max(0, pick - in.up)); play(SndMove); }
        if (in.turn) choose(in.turn);
        else if (in.ok) choose(0);
        return;
    }
    if (in.menu) { open(Paused); play(SndPick); return; }

    _sinceHurt += dt;
    if (_sinceHurt > 6 && shield < 60) shield = min(60.0, shield + 4 * dt);
    if (chainLeft > 0 && (chainLeft -= dt) <= 0) chain = 1;
    if (shield < 30 && (_alarm -= dt) <= 0) { _alarm = 1.6; play(SndAlarm, 0.5f); }

    _spawnIn -= dt;
    if (!_queue.empty() && _spawnIn <= 0 && (int)enemies.size() < min(4 + wave, 13)) {
        spawn(_queue.front()); _queue.erase(_queue.begin());
        _spawnIn = max(0.6, 2.2 - 0.14 * wave);
    }
    moveEnemies(dt);
    if (state == Play) shoot(dt, in);
    if (state == Play) fly(dt);
    fade(dt);
    if (state == Play && _queue.empty() && enemies.empty()) {
        if (_lull == 0) { shield = min(100.0, shield + 30); if (wave % 2 == 0) pulses = min(3, pulses + 1); score += 250 * wave; play(SndClear); banner = "Wave " + std::to_string(wave) + " cleared"; bannerFor = 2; }
        if ((_lull += dt) > 2.8) nextWave();
    }
}

M3 Bot::look(const Game &g, double dt, Input &in)
{
    V3 f = polar(az, alt, 1);
    V3 want = f; double most = -1e9;
    for (auto &o : g.orbs) { double s = 60 - len(o.pos) * 2 - angle(f, o.pos) * 0.3; if (s > most) { most = s; want = o.pos; } }
    for (auto &e : g.enemies) { double s = (e.kind == Rusher ? 50 - len(e.pos) * 0.7 : 0) - angle(f, e.pos) * 0.3 - (g.guarded(e) ? 60 : 0); if (s > most) { most = s; want = e.pos + e.vel * 0.1; } }
    double a = atan2(want.x, -want.z) / kDeg, b = asin(unit(want).y) / kDeg, d = remainder(a - az, 360), e = b - alt, l = hypot(d, e), m = speed * dt;
    double k = l > 0 ? min(m, l * min(1.0, dt * 9)) / l : 0;
    az += d * k; alt += e * k;
    in.fire = l < 6 && most > -1e8;
    lockFor += dt;
    in.lock = lockFor < 1.6; if (lockFor > 4.5) lockFor = 0;
    in.pulse = g.shield < 35 && g.orbs.size() + g.enemies.size() > 4;
    return mul(rotY(-az * kDeg), rotX(alt * kDeg));
}
