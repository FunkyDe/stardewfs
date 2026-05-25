#define FUSE_USE_VERSION 318

#include "parser.h"
#include <assert.h>
#include <errno.h>
#include <fcntl.h>
#include <fuse.h>
#include <limits.h>
#include <string.h>
#include <sys/stat.h>

static const char *filename = "/hello.txt";
static const char *contents = "Hello from FUSE!\n";

static const mode_t SFS_RDONLY = 0444;
static const mode_t SFS_DIRDEFAULT = 0755;

static int fs_getattr(const char *path, struct stat *st,
                      struct fuse_file_info *fi) {
    (void)fi;
    memset(st, 0, sizeof(struct stat));

    if (strcmp(path, "/") == 0) {
        st->st_mode = S_IFDIR | SFS_DIRDEFAULT;
        st->st_nlink = 2;
        return 0;
    }

    if (strcmp(path, filename) == 0) {
        st->st_mode = S_IFREG | SFS_RDONLY;
        st->st_nlink = 1;
        st->st_size = (off_t)strlen(contents);
        return 0;
    }

    return -ENOENT;
}

static int fs_readdir(const char *path, void *buf, fuse_fill_dir_t filler,
                      off_t off, struct fuse_file_info *fi,
                      enum fuse_readdir_flags flags) {
    (void)off;
    (void)fi;
    (void)flags;

    if (strcmp(path, "/") != 0)
        return -ENOENT;

    filler(buf, ".", nullptr, 0, FUSE_FILL_DIR_DEFAULTS);
    filler(buf, "..", nullptr, 0, FUSE_FILL_DIR_DEFAULTS);
    filler(buf, filename + 1, nullptr, 0, FUSE_FILL_DIR_DEFAULTS);

    return 0;
}

static int fs_open(const char *path, struct fuse_file_info *fi) {
    if (strcmp(path, filename) != 0)
        return -ENOENT;

    if ((fi->flags & O_ACCMODE) != O_RDONLY)
        return -EACCES;

    return 0;
}

static int fs_read(const char *path, char *buf, size_t size, off_t offset,
                   struct fuse_file_info *fi) {
    (void)fi;

    assert(offset >= 0);

    if (strcmp(path, filename) != 0)
        return -ENOENT;

    size_t len = strlen(contents);
    size_t off = (size_t)offset;

    if (off < len) {
        if (off + size > len)
            size = len - off;
        memcpy(buf, contents + off, size);
    } else {
        size = 0;
    }

    if (size > INT_MAX) {
        return -EOVERFLOW;
    }
    return (int)size;
}

static struct fuse_operations ops = {
    .getattr = fs_getattr,
    .readdir = fs_readdir,
    .open = fs_open,
    .read = fs_read,
};

int main(int argc, char *argv[]) {
    do_nothing();
    return fuse_main(argc, argv, &ops, NULL);
}
