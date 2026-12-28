// SPDX-License-Identifier: GPL-3.0-only
// Simulator callbacks only. No browser or Steam libraries are loaded.
#import <UIKit/UIKit.h>
static NSMutableArray *jobs;
static void later(dispatch_block_t work) { [jobs addObject:[work copy]]; }
#define dispatch_async(queue,...) later(__VA_ARGS__)
#import "../app/CefHost.m"
#if !TARGET_OS_SIMULATOR
#error Simulator only
#endif
void probe_log(const char *fmt, ...) {}
void controls_composition(int state) {}
void controls_keyboard(bool open) {}
void catch_crashes(void) {}
void gamescope_keep(NSData *json) {}
void gamescope_wants(NSData *json) {}
NSString *steam_play_tools(void) { return nil; }
NSString *gamescope_screen(void) { return nil; }
void valve_works(void) { abort(); }
#undef dispatch_async

@interface Trackpad : UIPanGestureRecognizer
@property CGPoint total;
@property UIGestureRecognizerState phase;
@end
@implementation Trackpad
- (UIGestureRecognizerState)state { return self.phase; }
- (CGPoint)translationInView:(UIView *)view { return self.total; }
- (CGPoint)locationInView:(UIView *)view { return CGPointMake(40, 70); }
@end

static int calls, x, y, dx, dy;
static void CEF_CALLBACK wheel(cef_browser_host_t *host, const cef_mouse_event_t *e, int a, int b) {
    x = e->x; y = e->y; dx = a; dy = b; ++calls;
}
@interface CefScreen (Test)
- (void)scroll:(UIPanGestureRecognizer *)pan;
@end

int main(void) { @autoreleasepool {
    CefScreen *s = [[CefScreen alloc] initWithFrame:CGRectMake(0, 0, 320, 200)];
    UIPanGestureRecognizer *r = (id)s.gestureRecognizers.firstObject;
    if (!r || ![s respondsToSelector:@selector(scroll:)]) return 1;
    if (r.allowedTouchTypes.count || r.allowedScrollTypesMask != UIScrollTypeMaskContinuous) return 2;
    CALayer *l = CALayer.layer;
    l.frame = CGRectMake(10, 20, 150, 100);
    [s.layer addSublayer:l];
    Window w = {.x = 10, .y = 20, .w = 150, .h = 100};
    cef_browser_host_t host = {.send_mouse_wheel_event = wheel};
    Page p = {.host = &host, .window = &w, .layer = (__bridge CFTypeRef)l};
    pages[0] = &p;
    Trackpad *pan = [Trackpad new];
    pan.phase = UIGestureRecognizerStateBegan;
    pan.total = CGPointMake(0, 0.3);
    [s scroll:pan];
    if (calls) return 3;
    pan.phase = UIGestureRecognizerStateChanged;
    pan.total = CGPointMake(-2, 0.7);
    [s scroll:pan];
    if (calls != 1 || x != 30 || y != 50 || dx != -2 || dy != 1) return 4;
    l.hidden = YES;
    pan.total = CGPointMake(0, 9);
    [s scroll:pan];
    if (calls != 1) return 5;
    l.hidden = NO;
    pan.total = CGPointMake(0, 7);
    [s scroll:pan];
    if (calls != 2 || dx || dy != -2) return 6;
    pan.phase = UIGestureRecognizerStateCancelled;
    pan.total = CGPointMake(0, 30);
    [s scroll:pan];
    pan.phase = UIGestureRecognizerStateBegan;
    pan.total = CGPointMake(0, 1);
    [s scroll:pan];
    if (calls != 3 || dy != 1) return 7;
    pages[0] = NULL;
    pan.phase = UIGestureRecognizerStateEnded;
    pan.total = CGPointMake(0, 15);
    [s scroll:pan];
    printf("wheel callbacks=%d\n", calls);
    return calls != 3;
}}
