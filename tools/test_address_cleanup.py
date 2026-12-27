# SPDX-License-Identifier: GPL-3.0-only
"""Check the shutdown decision on macOS with controlled memory failures."""
from pathlib import Path
import subprocess
import sys
import tempfile

def program(session, windows):
    def part(start, end):
        pos = session.index(start)
        return session[pos:session.index(end, pos)]
    first = 'static int let_go' if 'static int let_go' in session else 'static void let_go'
    rollback = windows.split('        session_end(restore);', 1)[1].split('        dispatch_async(dispatch_get_main_queue()', 1)[0]
    return r"""
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/param.h>
#include <os/lock.h>
static int mode, returned, recycled, calls;
static bool unclean;
static struct { uint64_t from, to; } place[2];
static int places;
static os_unfair_lock places_lock = OS_UNFAIR_LOCK_INIT;
static void check_places(void) {}
static void return_lent(void) { returned++; }
static void code_pool_empty(void) { recycled++; }
static void keep_room(void) { recycled++; }
bool keep_addresses(uint64_t at, size_t len) { return true; }
static int give_back(uint64_t at, uint64_t size) { calls++; return calls == mode ? -1 : 0; }
static void *try_malloc(size_t bytes) { return mode == 3 ? NULL : malloc(bytes); }
#define try_free free
#define REAL(x) try_##x
""" + part(first, '// The heap') + part('__attribute__((visibility("default"))) bool windows_can_start', '\n') + r"""
static void after_session(void) {
""" + rollback + r"""
}
int main(void) {
    int errors = 0;
    for (mode = 0; mode <= 3; mode++) {
        calls = returned = recycled = 0;
        unclean = false;
        places = 1;
        place[0].from = 0x70fffff000;
        place[0].to = 0x7400001000;
        free_places();
        after_session();
        printf("failure=%d calls=%d handed_back=%d recycled=%d restart=%d\n",
               mode, calls, returned, recycled, windows_can_start());
        if (!mode) assert(calls == 2 && returned && recycled == 2 && windows_can_start());
        else {
            errors += returned || recycled || windows_can_start();
            assert(calls == (mode == 3 ? 0 : 2));
        }
        assert(os_unfair_lock_trylock(&places_lock));
        os_unfair_lock_unlock(&places_lock);
        if (mode == 3) assert(places == 1);
        if (mode == 2 && errors) break; // Unpatched code would dereference a null allocation next.
    }
    return !!errors;
}
"""
if __name__ == '__main__':
    wine = Path(__file__).resolve().parents[1] / 'wine'
    source = program((wine/'Session.m').read_text(), (wine/'Windows.m').read_text())
    if sys.argv[1:] == ['--emit']:
        print(source)
    else:
        with tempfile.TemporaryDirectory() as folder:
            exe = Path(folder) / 'cleanup'
            subprocess.run(['cc', '-Wall', '-Werror', '-x', 'c', '-', '-o', exe], input=source, text=True, check=True)
            subprocess.run([exe], check=True)
