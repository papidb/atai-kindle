/* Minimal BSD flock adapter for the pinned build's `flock 9` invocation. */
#include <sys/file.h>
#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>

int main(int argc, char **argv) {
    if (argc != 2) { fprintf(stderr, "usage: flock FD\n"); return 2; }
    char *end = NULL;
    errno = 0;
    long fd = strtol(argv[1], &end, 10);
    if (errno || !end || *end || fd < 0 || fd > INT_MAX) return 2;
    while (flock((int)fd, LOCK_EX) == -1) {
        if (errno == EINTR) continue;
        perror("flock"); return 1;
    }
    return 0;
}
