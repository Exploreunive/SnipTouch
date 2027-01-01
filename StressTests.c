// Deterministic event generator, no device, GUI or real-time dependencies.
// Build with -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer.
#include "GestureGate.h"
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>

enum { steps = 10000000, seed = 0x5EED0211 };
static uint32_t stream = seed;
static unsigned failures, step;
static uint32_t nextWord(void) {
    uint32_t x = stream;
    x ^= x << 13;
    x ^= x >> 17;
    x ^= x << 5;
    return stream = x;
}
// Do not disable these checks when -DNDEBUG is used.
#define REQUIRE(expr) do { if (!(expr)) { \
    if (++failures <= 6) fprintf(stderr, \
        "FAIL seed=%08x step=%u rng=%08" PRIx32 " line=%d: %s\n", \
        (unsigned)seed, step, stream, __LINE__, #expr); \
} } while (0)

static const Point2 a = {0.37,0.63}, b = {0.52,0.63};
static const Point2 p = {-500,420}; // negative screen coordinates on a second display

// Count accepted presses separately from the implementation. A click can
// never fire twice or after a confirmed drag, including a drag back to origin.
static void randomStream(void) {
    Gate g = {0};
    double now=1, pressed=0, fired=0;
    bool pending=false, moved=false, extra=false;
    uint64_t device=1, owner=0;
    unsigned accepted=0, completed=0, ignored=0, cancelled=0, stale=0, reset=0;
    for (step=1; step<=steps; step++) {
        uint32_t r=nextWord();
        unsigned op=r&31u;
        // Most successive events are close. Some gaps model delayed events,
        // missed releases and the first event after prolonged inactivity.
        now+=((r>>5)&63u)==0 ? 2.0 : (1+((r>>11)&31u))*.001;
        if ((r&0x00ff0000u)==0) device=3-device;
        const bool oldOwned=g.owned;
        const double oldShot=g.lastShot;
        if (op<=14) {
            int count=op<4 ? 0 : op<6 ? 1 : op<13 ? 2 : op==13 ? 3 : 4;
            Point2 first=a, second=b;
            if (op==12) {first.x-=.15;second.x+=.15;}
            if (op==11) {first.y+=.005;second.x-=.004;}
            contacts(&g,count,first,second,device,now);
            if (pending && owner==device && count>2) extra=true;
        } else if (op<=16) {
            blockGesture(&g);
        } else if (op<=22) {
            bool ok=(r & 0x03000000u)!=0, modifier=(r & 0x1c000000u)==0;
            bool running=(r & 0xe0000000u)!=0;
            double age=now-g.lastFrame;
            if (age>.14) stale++;
            bool got=acquireClick(&g,p,now,ok,modifier,running);
            if (got) {
                REQUIRE(ok && !modifier && running && g.owned);
                REQUIRE(!pending || now-pressed>=.90);
                REQUIRE(g.count==2 && age>=0 && age<.135);
                REQUIRE(fired==0 || now-fired>=.48);
                REQUIRE(g.downTime==now);
                // "device" selects the next contact source. This down
                // belongs to the last touch frame that armed the gate.
                pressed=now; owner=g.device; accepted++;
                pending=true; moved=false; extra=false;
            } else {
                REQUIRE(oldOwned || !g.owned);
                ignored++;
            }
        } else if (op<=25) {
            Point2 q=p;
            if (op==25) {q.x-=30; moved=true;}
            checkMovement(&g,q);
        } else if (op<31) {
            Point2 end=p;
            bool far=op==30;
            if (far) end.y+=20;
            bool shot=releaseClick(&g,end,now);
            if (shot) {
                REQUIRE(oldOwned && pending && !moved && !far && !extra);
                REQUIRE(now>=pressed && now-pressed<.90);
                REQUIRE(fired==0 || now-fired>=.48);
                REQUIRE(g.lastShot==now);
                fired=now; completed++;
            } else {
                REQUIRE(g.lastShot==oldShot);
                if (pending) cancelled++;
            }
            REQUIRE(!g.owned);
            pending=false;
        } else if (r & 0x80000000u) {
            // A reset stands for revoking permissions or waking from sleep.
            g=(Gate){0}; pending=false; fired=0; reset++;
        } else {
            if (eligible(&g,now)) {
                REQUIRE(!g.owned && g.count==2 && !g.blocked);
                REQUIRE(now>=g.lastFrame && now-g.lastFrame<.135);
            }
        }
        if (op<26) REQUIRE(g.lastShot==oldShot);
        if (op<17 || (op>=23 && op<=25)) REQUIRE(oldOwned || !g.owned);
        if (!g.owned) pending=false;
        REQUIRE(g.owned==pending && completed<=accepted);
        REQUIRE(isfinite(g.lastFrame) && isfinite(g.lastShot) && isfinite(g.downTime));
    }
    REQUIRE(accepted>1000 && completed>1000 && ignored>1000 && cancelled>1000 && stale>1000 && reset>1000);
    printf("seed=0x%08x steps=%u accepted=%u fired=%u rejected=%u cancelled=%u stale=%u resets=%u failures=%u\n",
           (unsigned)seed, steps, accepted, completed, ignored, cancelled, stale, reset, failures);
}

// Isolated probes complement the valid input stream. Each starts in a known
// state, so an invalid input cannot make a later probe pass by accident.
static void boundaryProbes(void) {
    unsigned before=failures;
    const double invalid[]={NAN, INFINITY, -INFINITY, -.01, 1.01};
    for (unsigned i=0; i<1000; ++i) {
        step=steps+1+i;
        Gate g={0};
        double t=1.+(nextWord()%10000u)*.01;
        Point2 first=a,second=b;
        double bad=invalid[nextWord()%5u];
        switch (nextWord()&3u) {
            case 0: first.x=bad; break;
            case 1: first.y=bad; break;
            case 2: second.x=bad; break;
            default: second.y=bad; break;
        }
        contacts(&g,2,first,second,1,t);
        REQUIRE(!acquireClick(&g,p,t+.01,true,false,true));
        g=(Gate){0};
        contacts(&g,2,a,b,1,t);
        REQUIRE(acquireClick(&g,p,t+.01,true,false,true));
        contacts(&g,0,a,b,1,t+.03); // lost up
        contacts(&g,2,a,b,1,t+2.5);
        REQUIRE(acquireClick(&g,p,t+2.51,true,false,true));
        REQUIRE(releaseClick(&g,p,t+2.55));
        REQUIRE(!releaseClick(&g,p,t+2.57));
    }
    printf("isolated malformed-contact and lost-up probes: 1000 rounds, failures=%u\n",failures-before);
}

int main(void) {
    randomStream();
    boundaryProbes();
    return failures ? EXIT_FAILURE : EXIT_SUCCESS;
}
