/* binderfs-add.c - create a binder device inside a mounted binderfs.
 *
 * binderfs has no device nodes until something asks for them: you open binder-control and ioctl
 * BINDER_CTL_ADD with the name you want. Android's init does this at boot; on a test guest there is
 * no Android, so this tiny program stands in for it. Built static so it can live in a busybox
 * initramfs.
 */
#include <stdio.h>
#include <string.h>
#include <fcntl.h>
#include <errno.h>
#include <unistd.h>
#include <sys/ioctl.h>

#define BINDERFS_MAX_NAME 255

struct binderfs_device {
    char name[BINDERFS_MAX_NAME + 1];
    unsigned int major;
    unsigned int minor;
};

#define BINDER_CTL_ADD _IOWR('b', 1, struct binderfs_device)

int main(int argc, char **argv)
{
    struct binderfs_device dev;
    int fd;

    if (argc < 3) {
        fprintf(stderr, "usage: binderfs-add /dev/binderfs/binder-control NAME\n");
        return 2;
    }
    fd = open(argv[1], O_RDONLY | O_CLOEXEC);
    if (fd < 0) {
        fprintf(stderr, "open %s: %s\n", argv[1], strerror(errno));
        return 1;
    }
    memset(&dev, 0, sizeof dev);
    strncpy(dev.name, argv[2], BINDERFS_MAX_NAME);
    if (ioctl(fd, BINDER_CTL_ADD, &dev) < 0) {
        fprintf(stderr, "ioctl BINDER_CTL_ADD %s: %s\n", argv[2], strerror(errno));
        close(fd);
        return 1;
    }
    printf("BINDERFS_ADD=%s major=%u minor=%u\n", dev.name, dev.major, dev.minor);
    close(fd);
    return 0;
}
