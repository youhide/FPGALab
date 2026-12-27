// Trusted single-thread Linux launcher, before any guest code executes.
// Removes the dependency on GNU closefrom spawn actions. Fail closed
// if the descriptor inventory cannot be obtained.
#define _POSIX_C_SOURCE 200809L
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdlib.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <unistd.h>

int main(int argc,char **argv){
    if(argc!=3||argv[1][0]!='/'||argv[2][0]!='3'||argv[2][1]!='\0')return 126;
    struct stat st;
    if(fstat(3,&st)||!S_ISSOCK(st.st_mode))return 126;
    int type=0;socklen_t size=sizeof(type);
    if(getsockopt(3,SOL_SOCKET,SO_TYPE,&type,&size)||type!=SOCK_STREAM)return 126;
    struct sockaddr_storage peer;socklen_t peer_size=sizeof(peer);
    if(getpeername(3,(struct sockaddr*)&peer,&peer_size)||peer.ss_family!=AF_UNIX)return 126;
    DIR *dir=opendir("/proc/self/fd");if(!dir)return 126;
    const int iterator=dirfd(dir);
    for(;;){
        errno=0;struct dirent *entry=readdir(dir);
        if(!entry){if(errno){closedir(dir);return 126;}break;}
        char *end=NULL;errno=0;long fd=strtol(entry->d_name,&end,10);
        if(errno||!end||*end||fd<4||fd>INT_MAX||fd==iterator)continue;
        // Linux close releases the descriptor even when reporting EINTR;
        // retrying could close an unrelated reused descriptor. There are
        // no concurrent threads or descriptor opens in this launcher.
        if(close((int)fd)&&errno!=EBADF&&errno!=EINTR){closedir(dir);return 126;}
    }
    // Verify the final inventory before guest execution. If an unexpected
    // descriptor survived the first scan, refuse rather than leak it.
    rewinddir(dir);
    for(;;){
        errno=0;struct dirent *entry=readdir(dir);
        if(!entry){if(errno){closedir(dir);return 126;}break;}
        char *end=NULL;errno=0;long fd=strtol(entry->d_name,&end,10);
        if(!errno&&end&&!*end&&fd>=4&&fd<=INT_MAX&&fd!=iterator){closedir(dir);return 126;}
    }
    if(closedir(dir))return 126;
    if(fcntl(3,F_SETFD,0)==-1)return 126;
    char fdarg[]="3";char locale[]="LANG=C";
    char *child_argv[]={argv[1],fdarg,NULL};char *child_env[]={locale,NULL};
    execve(argv[1],child_argv,child_env);
    return 127;
}
