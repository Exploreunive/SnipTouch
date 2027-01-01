// Synthetic replay only. Measures CPU time for the gate and replay loop.
// mkdir -p build && cc -std=c11 -O2 -ISources/SnipTouch Tools/GestureBench.c -o build/GestureBench && ./build/GestureBench
#include "GestureGate.h"
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

enum { Down=3, Up, ScrollOrPinch, Drag, Cycles=300000, Samples=7 };
typedef struct { int kind; double t; Point2 p[2]; bool expected; } Event;
static Event trace[128];
static unsigned length;

static void add(int kind,double t,double dx,double dy,bool expected) {
    if (length>=sizeof trace/sizeof *trace) abort();
    trace[length++]=(Event){kind,t,{{.4-dx,.5+dy},{.55+dx,.5+dy}},expected};
}

static void prepare(void) {
    // Two ordinary presses one second apart, with staggered contacts.
    for (int i=0;i<2;i++) {
        add(1,i,0,0,false); add(2,i+.03,0,0,false);
        add(Down,i+.08,0,0,true); add(Up,i+.17,0,0,true);
        add(0,i+.19,0,0,false);
    }
    // Two-finger scroll, pinch, then a one-finger move and click.
    for (int k=0;k<3;k++) {
        for (int j=0;j<24;j++) {
            double t=2+k+.008*j;
            add(k==2?1:2,t,k==1?.004*j:0,k==1?0:.008*j,false);
            if (k!=2 && j==2) add(ScrollOrPinch,t+.001,0,0,false);
        }
        if (k==2) {add(Down,4.2,0,0,false); add(Up,4.3,0,0,false);}
        add(0,k+2.31,0,0,false);
    }
    // Dragging back to the start cannot turn the drag into a capture.
    add(2,5,0,0,false); add(Down,5.06,0,0,true);
    add(Drag,5.12,0,0,false); add(Up,5.25,0,0,false); add(0,5.3,0,0,false);
}

static int replay(int cycles,double *elapsed) {
    Gate gate={0};
    const Point2 cursor={410,260};
    unsigned errors=0,shots=0;
    clock_t start=clock();
    for (int i=0;i<cycles;i++) for (unsigned j=0;j<length;j++) {
        const Event *e=&trace[j];
        double t=6.0*i+1+e->t;
        bool result=false;
        switch (e->kind) {
            case Down: result=acquireClick(&gate,cursor,t,true,false,true); break;
            case Up: result=releaseClick(&gate,cursor,t); shots+=result; break;
            case ScrollOrPinch: blockGesture(&gate); break;
            case Drag: checkMovement(&gate,(Point2){460,260}); break;
            default: result=contactFrame(&gate,e->kind,e->p,1,t); break;
        }
        errors+=result!=e->expected;
    }
    clock_t end=clock();
    if (start==(clock_t)-1 || end<=start || errors || shots!=2u*(unsigned)cycles) {
        fprintf(stderr,"Invalid run: %u captures, %u mismatches, check CPU clock\n",shots,errors);
        return 1;
    }
    *elapsed=(double)(end-start)/CLOCKS_PER_SEC;
    return 0;
}

int main(void) {
    double samples[Samples],time;
    prepare();
    if (replay(5000,&time)) return 1;
    for (int i=0;i<Samples;i++) {
        if (replay(Cycles,&time)) return 1;
        int j=i;
        while (j>0 && samples[j-1]>time) {samples[j]=samples[j-1];j--;}
        samples[j]=time;
    }
    printf("%d trials, %u events per trial, %d captures, 0 failures\n",Samples,length*Cycles,2*Cycles);
    printf("CPU seconds min/median/max %.6f / %.6f / %.6f, median %.2f ns/event\n",
           samples[0],samples[Samples/2],samples[Samples-1],samples[Samples/2]*1e9/(length*Cycles));
    return 0;
}
