/* Select a relocatable fontconfig file for AWT unless the caller chose one. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

__attribute__((constructor))
static void fontconfig_init(void) {
    const char *current = getenv("FONTCONFIG_FILE");
    if (current && current[0]) return;
    Dl_info self;
    char location[PATH_MAX], config[PATH_MAX];
    if (!dladdr((void *)fontconfig_init, &self) || !self.dli_fname ||
        !realpath(self.dli_fname, location)) return;
    for (int i = 0; i < 2; ++i) {
        char *end = strrchr(location, '/');
        if (!end) return;
        *end = '\0';
    }
    int n = snprintf(config, sizeof(config), "%s/conf/fonts/fonts.conf", location);
    if (n > 0 && (size_t)n < sizeof(config) && access(config, R_OK) == 0)
        setenv("FONTCONFIG_FILE", config, 1);
}
