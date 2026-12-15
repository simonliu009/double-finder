#include "clibarchive.h"

#include <locale.h>
#include <pthread.h>
#include <xlocale.h>

/* macOS 11 ships libarchive 3.3.x. Its ZIP writer expects the multibyte
 * pathname field to be available. archive_entry_set_pathname_utf8() can leave
 * that field unset when the process locale is C, and the ZIP writer then
 * dereferences NULL. Set strings with a UTF-8 thread locale so libarchive
 * stores both representations without changing the app's process-wide locale.
 */
static pthread_once_t df_utf8_locale_once = PTHREAD_ONCE_INIT;
static locale_t df_utf8_locale;

static void df_init_utf8_locale(void) {
    df_utf8_locale = newlocale(LC_CTYPE_MASK, "en_US.UTF-8", (locale_t)0);
}

static locale_t df_enter_utf8_locale(void) {
    pthread_once(&df_utf8_locale_once, df_init_utf8_locale);
    if (df_utf8_locale == (locale_t)0)
        return (locale_t)0;
    return uselocale(df_utf8_locale);
}

int df_archive_entry_set_pathname_utf8(struct archive_entry *entry, const char *path) {
    locale_t previous = df_enter_utf8_locale();
    if (previous == (locale_t)0)
        return -1;
    archive_entry_set_pathname(entry, path);
    uselocale(previous);
    return 0;
}

int df_archive_entry_set_symlink_utf8(struct archive_entry *entry, const char *path) {
    locale_t previous = df_enter_utf8_locale();
    if (previous == (locale_t)0)
        return -1;
    archive_entry_set_symlink(entry, path);
    uselocale(previous);
    return 0;
}
