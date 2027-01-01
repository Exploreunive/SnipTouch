#include "GestureGate.h"
#include <assert.h>
#include <stdio.h>
static Point2 fingers[4]={{.2,.4},{.32,.4},{.44,.4},{.56,.4}};
static const Point2 p={200,300};
static bool frame(Gate *g,int n,double now,uint64_t device) {
    return contactFrame(g,n,fingers,device,now);
}
static bool stroke(Gate *g,double now,uint64_t device) {
    int n=needed(g);
    assert(!frame(g,1,now,device));
    assert(!frame(g,n,now+.02,device));
    if (light(g)) {
        assert(!frame(g,n-1,now+.07,device));
        return frame(g,0,now+.10,device);
    }
    if (!acquireClick(g,p,now+.04,true,false,true)) {
        assert(!twice(g) && !cooled(g,now+.04));
        frame(g,0,now+.07,device); return false;
    }
    assert(!frame(g,0,now+.07,device));
    return releaseClick(g,p,now+.10);
}
int main(void) {
    Gate g={0};
    assert(needed(&g)==2 && !light(&g) && !twice(&g));
    for (unsigned m=0;m<12;m++) {
        g=(Gate){.mode=m};
        int n=2+m/4;
        assert(needed(&g)==n && light(&g)==!!(m&2) && twice(&g)==!!(m&1));
        assert(stroke(&g,1.,7)==!twice(&g));
        assert(stroke(&g,1.20,7)==twice(&g));
        assert(!frame(&g,0,1.32,7));
        if (twice(&g)) {
            assert(!stroke(&g,2.,7)); assert(!stroke(&g,2.2,8));
            assert(!stroke(&g,3.,8)); assert(stroke(&g,3.20,8));
            assert(!stroke(&g,4.,7));
            fingers[0].x-=.18; assert(!stroke(&g,4.2,7)); fingers[0].x+=.18;
        }
        for(int mismatch=1;mismatch<=5;mismatch++) {
            if (mismatch==n) continue;
            g=(Gate){.mode=m};
            assert(!frame(&g,mismatch,6,7));
            assert(!acquireClick(&g,p,6.02,true,false,true));
            assert(!frame(&g,0,6.1,7));
        }
        g=(Gate){.mode=m};
        frame(&g,n,7,7);
        fingers[n-1].x+=.16; frame(&g,n,7.02,7); fingers[n-1].x-=.16;
        assert(!acquireClick(&g,p,7.03,true,false,true)); assert(!frame(&g,0,7.04,7));
        frame(&g,n,8,7); blockGesture(&g); assert(!frame(&g,0,8.1,7));
        frame(&g,n,9,7); assert(!frame(&g,0,9.5,7));
        if (light(&g)) {
            frame(&g,n,10,7); assert(!acquireClick(&g,p,10.02,true,false,true));
            blockGesture(&g); assert(!frame(&g,0,10.1,7));
        } else if (twice(&g)) {
            frame(&g,n,11,7); assert(acquireClick(&g,p,11.01,true,false,true));
            assert(!releaseClick(&g,p,11.06));
            assert(acquireClick(&g,p,11.24,true,false,true));
            assert(releaseClick(&g,p,11.28));
        }
    }
    puts("All 12 presets, timing, device mixing, stationary double press and rejection cases: PASS");
}
