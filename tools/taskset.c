#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <sched.h>
int main(int argc, char **argv){
    if(argc<3){fprintf(stderr,"use: taskset MASK PROG [args..]\n");return 1;}
    unsigned long mask=strtoul(argv[1],0,16);
    cpu_set_t s; CPU_ZERO(&s);
    for(int i=0;i<64;i++) if(mask&(1UL<<i)) CPU_SET(i,&s);
    if(sched_setaffinity(0,sizeof(s),&s)) perror("aff");
    execvp(argv[2], &argv[2]);
    perror("exec"); return 1;
}
