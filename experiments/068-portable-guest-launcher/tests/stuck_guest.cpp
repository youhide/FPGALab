#include <csignal>
#include <unistd.h>
int main(){std::signal(SIGTERM,SIG_IGN);for(;;)pause();}
