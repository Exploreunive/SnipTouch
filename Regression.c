#include "GestureGate.h"
#include <stdio.h>
#include <stdlib.h>
static unsigned failures;
#define CHECK(x) do { if (!(x)) { printf("FAIL line %d: %s\n", __LINE__, #x); failures++; } } while(0)
int main(void) {
    const Point2 a={.35,.55}, b={.48,.55}, p={40,60};
    Gate g;
    double invalid[]={NAN,INFINITY,-.1,1.1};
    for (unsigned i=0;i<4;i++) {
        g=(Gate){0};
        contacts(&g,2,(Point2){invalid[i],.5},b,8,1);
        CHECK(!acquireClick(&g,p,1.01,true,false,true));
    }
    g=(Gate){0}; contacts(&g,2,a,b,9,2);
    CHECK(!acquireClick(&g,(Point2){NAN,42},2.01,true,false,true));
    g=(Gate){0}; contacts(&g,2,a,b,9,3);
    CHECK(acquireClick(&g,p,3.01,true,false,true));
    CHECK(!releaseClick(&g,(Point2){NAN,60},3.03));
    g=(Gate){0}; contacts(&g,2,a,b,9,4);
    CHECK(acquireClick(&g,p,4.01,true,false,true));
    contacts(&g,3,a,b,11,4.02); // different trackpad
    CHECK(releaseClick(&g,p,4.05));
    g=(Gate){0}; contacts(&g,2,a,b,9,5);
    blockGesture(&g); contacts(&g,2,a,b,9,6); // fingers resting after a scroll
    CHECK(!eligible(&g,6.02));
    contacts(&g,0,a,b,9,6.1); contacts(&g,2,a,b,9,6.12);
    CHECK(eligible(&g,6.13));
    g=(Gate){0}; contacts(&g,2,a,b,9,7);
    CHECK(acquireClick(&g,p,7.01,true,false,true));
    contacts(&g,0,a,b,9,7.02); contacts(&g,2,a,b,9,9);
    CHECK(acquireClick(&g,p,9.01,true,false,true)); // previous up lost
    CHECK(releaseClick(&g,p,9.06));
    CHECK(!releaseClick(&g,p,9.10));
    g=(Gate){0}; contacts(&g,2,a,b,9,10);
    contacts(&g,2,a,b,9,9.99);
    CHECK(!eligible(&g,10.01));
    printf("Gesture regression failures: %u\n",failures);
    return failures ? EXIT_FAILURE : EXIT_SUCCESS;
}
