// SPDX-License-Identifier: GPL-3.0-only
// Use a temporary Proton template and an existing file blocking a nested folder.
#import "../app/Games.m"
#if !TARGET_OS_SIMULATOR
#error Simulator only
#endif
void probe_log(const char *fmt, ...) {}
static void put(NSString *path, NSString *value) {
    assert([NSFileManager.defaultManager createDirectoryAtPath:path.stringByDeletingLastPathComponent
                                  withIntermediateDirectories:YES attributes:nil error:nil]);
    assert([value writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil]);
}
static NSString *read_text(NSString *path) {
    return [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
}
int main(void) { @autoreleasepool {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *root = [NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
    NSString *proton = [root stringByAppendingPathComponent:@"proton"];
    NSString *source = [root stringByAppendingPathComponent:@"files/share/default_pfx_arm64"];
    NSString *prefix = [root stringByAppendingPathComponent:@"pfx"];
    NSString *mark = [prefix stringByAppendingPathComponent:@"version"];
    NSString *save = [prefix stringByAppendingPathComponent:@"saved"];
    NSString *blocker = [prefix stringByAppendingPathComponent:@"nested"];
    put([source stringByAppendingPathComponent:@"system.reg"], @"registry");
    put([source stringByAppendingPathComponent:@"nested/needed"], @"required");
    put([source stringByAppendingPathComponent:@"saved"], @"template");
    put(save, @"player");
    put(blocker, @"keep");
    make_prefix(proton, prefix, nil);
    int premature = [fm fileExistsAtPath:mark];
    assert([read_text(blocker) isEqual:@"keep"]);
    assert([fm moveItemAtPath:blocker toPath:[root stringByAppendingPathComponent:@"aside"] error:nil]);
    make_prefix(proton, prefix, nil);
    int repaired = [read_text([prefix stringByAppendingPathComponent:@"nested/needed"]) isEqual:@"required"];
    int kept = [read_text(save) isEqual:@"player"];
    int ready = [read_text(mark) isEqual:@"1"];
    printf("premature=%d recovered=%d saved=%d version=%d\n",premature,repaired,kept,ready);
    assert([fm removeItemAtPath:root error:nil]);
    return premature || !repaired || !kept || !ready;
}}
