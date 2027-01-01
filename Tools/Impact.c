#include <stdio.h>
#include <stdlib.h>
#include <sys/resource.h>
#include <libproc.h>
#include <mach/mach_time.h>
#include <time.h>
#include <unistd.h>
#include <string.h>
static int readStats(int p,struct rusage_info_v6 *r) {
    return proc_pid_rusage(p,RUSAGE_INFO_V6,(rusage_info_t *)r);
}
int main(int argc,char **args){
    if(argc!=3) return 2;
    int pid=atoi(args[1]),seconds=atoi(args[2]);
    char path[PROC_PIDPATHINFO_MAXSIZE]={0};
    if(seconds<1 || seconds>300 || proc_pidpath(pid,path,sizeof path)<=0 ||
       !strstr(path,"/SnipTouch.app/Contents/MacOS/SnipTouch")) return 2;
    struct rusage_info_v6 a={0},b={0};
    mach_timebase_info_data_t info;
    mach_timebase_info(&info);
    if(readStats(pid,&a)){perror("read");return 1;}
    double t=clock_gettime_nsec_np(CLOCK_UPTIME_RAW); sleep(seconds);
    if(readStats(pid,&b)){perror("read");return 1;}
    if(a.ri_proc_start_abstime!=b.ri_proc_start_abstime) return 1;
    double elapsed=(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)-t)*1.e-9;
    double cpu=(b.ri_user_time-a.ri_user_time+b.ri_system_time-a.ri_system_time)*(double)info.numer/info.denom*1.e-9;
    printf("%.2f s | CPU %.4f s, %.3f%% of one core | footprint %.1f MiB | idle wakeups %llu\n",elapsed,cpu,100*cpu/elapsed,b.ri_phys_footprint/1048576.0,b.ri_pkg_idle_wkups-a.ri_pkg_idle_wkups);
    printf("peak %.1f MiB | interrupt wakeups %llu | writes %llu B | CPU cycles %llu",
           b.ri_lifetime_max_phys_footprint/1048576.,b.ri_interrupt_wkups-a.ri_interrupt_wkups,
           b.ri_diskio_byteswritten-a.ri_diskio_byteswritten,b.ri_cycles-a.ri_cycles);
    if (b.ri_energy_nj && b.ri_energy_nj>=a.ri_energy_nj)
        printf(" | task energy %.4f mJ / %.4f mW",(b.ri_energy_nj-a.ri_energy_nj)/1e6,
               (b.ri_energy_nj-a.ri_energy_nj)/1e6/elapsed);
    puts("");
}
