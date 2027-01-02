// Plays the game without a screen: the rules one by one, then whole games by a bot with a human-like turning speed.
#include "../src/game.h"
#include <algorithm>
#include <cstdio>
static int bad;
#define CHECK(ok, ...) do { bool o_ = (ok); bad += !o_; printf("%s ", o_ ? "ok  " : "FAIL"); printf(__VA_ARGS__); printf("\n"); } while (0)
static const double dt = 1.0 / 90;
static M3 facing(double az, double alt = 0) { return mul(rotY(-az * kDeg), rotX(alt * kDeg)); }
static void run(Game &g, double s, M3 h, Input in = {}) { for (double t = 0; t < s; t += dt) g.step(dt, h, {0, 0, 0}, in); }
static Input press(void (*f)(Input &)) { Input i; f(i); return i; }

int main()
{
    const Input ok = press([](Input &i) { i.ok = true; }), menu = press([](Input &i) { i.menu = true; }), fire = press([](Input &i) { i.fire = true; });
    { Game g; g.step(dt, facing(130), {0, 0, 0}, {}); CHECK(angle(g.gaze(), {0, 0, -1}) < 0.01, "wherever you face at the start is the front");
      run(g, 1, facing(150)); CHECK(fabs(angle(g.gaze(), polar(20, 0, 1))) < 0.01, "turning the head 20 degrees right looks 20 degrees right");
      g.step(dt, facing(130), {0, 0, 0}, ok); CHECK(g.state == Play && g.wave == 1, "A starts the game");
      Input t; t.turn = 1; g.step(dt, facing(130), {0, 0, 0}, t); CHECK(angle(g.gaze(), polar(30, 0, 1)) < 0.01, "the D-pad turns the seat 30 degrees right");
      t = {}; t.center = true; g.step(dt, facing(77), {0, 0, 0}, t); CHECK(angle(g.gaze(), {0, 0, -1}) < 0.01, "R centers again");
      g.step(dt, facing(77), {0, 0, 0}, menu); CHECK(g.state == Paused, "+ pauses");
      size_t n = g.enemies.size(); double time = g.bannerFor; (void)time; run(g, 5, facing(77)); CHECK(g.enemies.size() == n && g.state == Paused, "nothing moves while paused");
      g.step(dt, facing(77), {0, 0, 0}, menu); CHECK(g.state == Play, "+ goes on"); }
    { Game g; g.start(); g.step(dt, facing(0), {0, 0, 0}, {});
      for (int i = 0; i < 90 * 4; i++) g.step(dt, facing(0), {0, 0, 0}, fire);
      CHECK(g.hot > 0 || g.heat > 0.5, "holding the trigger heats the guns (%.2f)", g.heat); run(g, 3, facing(0)); CHECK(g.heat == 0 && g.hot <= 0, "they cool down"); }
    for (int level = 0; level < 3; level++) { // the same enemy, looked at with an error of 1.5 degrees, must die
        Game g(5); g.opt.level = level; g.start(); g.step(dt, facing(0), {0, 0, 0}, {});
        while (g.enemies.empty()) g.step(dt, facing(0), {0, 0, 0}, {});
        int k = 0; while (g.kills == 0 && k++ < 90 * 9) { V3 p = g.enemies[0].pos; g.step(dt, facing(atan2(p.x, -p.z) / kDeg + 1.5, asin(unit(p).y) / kDeg), {0, 0, 0}, k % 200 < 140 ? fire : Input()); }
        CHECK(g.kills > 0, "a drone dies under a wobbly sight (%.1f s)", k * dt); }
    { Game g(8); g.start(); g.step(dt, facing(0), {0, 0, 0}, {}); run(g, 9, facing(0)); int alive = (int)g.enemies.size(), most = 0;
      Input l; l.lock = true;
      for (auto e : std::vector<Enemy>(g.enemies)) for (int i = 0; i < 25; i++) { auto *p = g.find(e.id); if (!p) break; V3 q = p->pos; g.step(dt, facing(atan2(q.x, -q.z) / kDeg, asin(unit(q).y) / kDeg), {0, 0, 0}, l); most = std::max(most, (int)g.locked.size()); }
      run(g, 4, facing(0)); CHECK(alive >= 2 && most >= alive && g.kills + (int)g.enemies.size() >= alive && g.kills > 0, "missiles: %d enemies, %d locks, %d destroyed", alive, most, g.kills); }
    { Game g(3); g.start(); double t = 0; while (g.state == Play && t < 600) { g.step(dt, facing(0), {0, 0, 0}, {}); t += dt; } CHECK(g.state == Over && t > 35, "doing nothing loses, after %.0f s", t);
      g.step(dt, facing(0), {0, 0, 0}, ok); CHECK(g.state == Over, "a button still held does not skip the result"); run(g, 2, facing(0)); g.step(dt, facing(0), {0, 0, 0}, ok); CHECK(g.state == Play && g.shield == 100 && g.score == 0, "then A plays again"); }
    for (int around = 0; around < 2; around++) { Game g(4); g.opt.around = around; g.start(); double wide = 0; Bot b; Input in;
      for (int i = 0; i < 90 * 400 && g.state == Play; i++) { in = {}; M3 h = b.look(g, dt, in); g.shield = 100; g.step(dt, h, {0, 0, 0}, in); g.events.clear(); g.shakes.clear(); for (auto &e : g.enemies) if (e.kind != Pod) wide = fmax(wide, angle({e.pos.x, 0, e.pos.z}, {0, 0, -1})); }
      CHECK(around ? wide > 150 : wide < 80, "%s: up to %.0f degrees from the front, wave %d", around ? "all around" : "front only", wide, g.wave); }
    double mean[3];
    for (int level = 0; level < 3; level++) {
        double waves = 0, secs = 0; int lo = 99, hi = 0; size_t puffs = 0, bodies = 0;
        for (int seed = 1; seed <= 24; seed++) {
            Game g(seed * 77); g.opt.level = level; g.start(); Bot b; double t = 0;
            while (g.state == Play && t < 1500) { Input in; M3 h = b.look(g, dt, in); g.step(dt, h, {0, 0, 0}, in); t += dt; g.events.clear(); g.shakes.clear();
                puffs = std::max(puffs, g.puffs.size()); bodies = std::max(bodies, g.enemies.size());
                for (auto &e : g.enemies) if (!(len(e.pos) < 400)) { CHECK(false, "an enemy flew off"); return 1; } }
            waves += g.wave; secs += t; lo = std::min(lo, g.wave); hi = std::max(hi, g.wave);
        }
        mean[level] = waves / 24;
        printf("     bot, %s: wave %.1f on average (%d to %d), %.0f s a game; at most %zu sparks, %zu enemies\n", level == 0 ? "easy" : level == 1 ? "normal" : "hard", waves / 24, lo, hi, secs / 24, puffs, bodies);
    }
    CHECK(mean[0] > mean[1] && mean[1] > mean[2], "easy lasts longer than normal, and normal longer than hard");
    printf(bad ? "FAILED\n" : "all good\n");
    return bad != 0;
}
