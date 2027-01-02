// The sounds: nothing silent, nothing that clips, clicks at the end, or goes wrong.
#include "../src/synth.h"
#include <cstdio>
int main()
{
    int bad = 0;
    auto look = [&](const char *name, int i, const std::vector<float> &v, bool loop) {
        double peak = 0, sum = 0, mean = 0; bool sane = true;
        for (float x : v) { sane &= std::isfinite(x); peak = fmax(peak, fabs(x)); sum += x * x; mean += x; }
        double jump = loop ? fabs(v.front() - v.back()) : fabs(v.back());
        bool ok = sane && peak > 0.1 && peak <= 1 && jump < 0.1 && fabs(mean / v.size()) < 0.05;
        bad += !ok;
        printf("%s %s %d: %.2f s, peak %.2f, rms %.3f, end %.3f\n", ok ? "ok  " : "FAIL", name, i, v.size() / kRate, peak, sqrt(sum / v.size()), jump);
    };
    for (int i = 0; i < SndCount; i++) look("sound", i, sound((Snd)i), false);
    for (int i = 0; i < 2; i++) look("music", i, music(i), true);
    printf(bad ? "FAILED\n" : "all good\n");
    return bad != 0;
}
