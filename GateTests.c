#include "GestureGate.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    Gate g={0}; Point2 a={0.45,0.65}, b={0.57,0.65}, p={65,60};
    #define TOUCH(n,t) contacts(&g,n,a,b,9,t)
    #define DOWN(t) acquireClick(&g,p,t,true,false,true)
    #define UP(t) releaseClick(&g,p,t)
    // One finger and tap without a physical click
    TOUCH(1,1); assert(!DOWN(1.02)); TOUCH(0,1.1);
    TOUCH(2,2); TOUCH(0,2.05); assert(!DOWN(2.06)); assert(!UP(2.1));
    // Steady two-finger click, release order can vary
    TOUCH(2,3.0); assert(DOWN(3.01)); TOUCH(0,3.04); assert(UP(3.08)); assert(!UP(3.09));
    TOUCH(2,3.2); assert(!DOWN(3.21)); TOUCH(0,3.22);
    TOUCH(2,4); assert(DOWN(4.01)); assert(UP(4.04)); assert(!DOWN(4.05)); TOUCH(0,4.1);
    // Smart zoom, three-finger drag, four-finger swipe, scrolling and pinching
    for (int n=3;n<=5;n++) { TOUCH(n,5); TOUCH(2,5.02); assert(!DOWN(5.03)); TOUCH(0,5.04); }
    TOUCH(2,6); contacts(&g,2,(Point2){.35,.65},(Point2){.67,.65},9,6.02);
    assert(!DOWN(6.03)); TOUCH(0,6.04);
    TOUCH(2,7); blockGesture(&g); assert(!DOWN(7.03)); TOUCH(0,7.04);
    TOUCH(2,8); assert(!acquireClick(&g,p,8.01,false,false,true));
    assert(!acquireClick(&g,p,8.01,true,true,true)); assert(!acquireClick(&g,p,8.01,true,false,false));
    assert(!DOWN(8.2)); TOUCH(0,8.21);
    TOUCH(2,9); assert(DOWN(9.01)); checkMovement(&g,(Point2){75,60}); assert(!UP(9.05)); TOUCH(0,9.06);
    TOUCH(2,10); assert(DOWN(10.01)); assert(!UP(11)); TOUCH(0,11);
    TOUCH(2,12); assert(DOWN(12.01)); TOUCH(3,12.05); assert(!UP(12.06));
    TOUCH(0,12.1); TOUCH(2,13); assert(DOWN(13.01)); blockGesture(&g);
    contacts(&g,2,(Point2){.48,.65},b,9,13.04); TOUCH(0,13.06); assert(UP(13.1));
    assert(!UP(13.2));
    puts("Gate: PASS (tap, click, duplicate, held click, drag, scroll, pinch, multitouch, stale, modifiers, mouse, unavailable)");
}
