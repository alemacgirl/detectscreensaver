//
//  AppDelegate.m
//  detectscreensaver
//
//  Created by Alejandra on 23/03/2026.
//

#import "AppDelegate.h"
#import <CoreGraphics/CoreGraphics.h>

static NSString * const kSelectedDisplaysKey = @"SelectedDisplayIDs";

@interface AppDelegate ()
@property (strong, nonatomic) NSStatusItem *statusItem;
// Set of NSNumber-wrapped CGDirectDisplayIDs the user wants throttled
@property (strong, nonatomic) NSMutableSet<NSNumber *> *selectedDisplayIDs;
@end

@implementation AppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)aNotification {
    // Hide all windows — we only live in the menu bar
    for (NSWindow *window in NSApplication.sharedApplication.windows) {
        [window orderOut:nil];
    }

    // Restore persisted selection
    NSArray *saved = [NSUserDefaults.standardUserDefaults arrayForKey:kSelectedDisplaysKey];
    self.selectedDisplayIDs = [NSMutableSet set];
    for (NSNumber *n in saved) {
        [self.selectedDisplayIDs addObject:n];
    }

    [self setupStatusItem];

    NSDistributedNotificationCenter *dnc = [NSDistributedNotificationCenter defaultCenter];
    [dnc addObserver:self
            selector:@selector(screensaverDidStart:)
                name:@"com.apple.screensaver.didstart"
              object:nil];
    [dnc addObserver:self
            selector:@selector(screensaverDidStop:)
                name:@"com.apple.screensaver.didstop"
              object:nil];

    NSLog(@"detectscreensaver: monitoring screensaver activation");
}

#pragma mark - Status Item

- (void)setupStatusItem {
    self.statusItem = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];

    NSImage *icon = [NSImage imageWithSystemSymbolName:@"display" accessibilityDescription:@"detectscreensaver"];
    if (icon) {
        icon.template = YES;
        self.statusItem.button.image = icon;
    } else {
        self.statusItem.button.title = @"SS";
    }

    [self rebuildMenu];
}

- (void)rebuildMenu {
    NSMenu *menu = [[NSMenu alloc] init];

    // --- Displays section ---
    NSArray<NSDictionary *> *highRefreshDisplays = [self displaysWithRefreshRateAbove:60];

    if (highRefreshDisplays.count > 0) {
        NSMenuItem *header = [[NSMenuItem alloc] initWithTitle:@"Throttle to 60hz on screensaver:"
                                                        action:nil
                                                 keyEquivalent:@""];
        header.enabled = NO;
        [menu addItem:header];

        for (NSDictionary *info in highRefreshDisplays) {
            NSNumber *displayIDNum = info[@"id"];
            NSString *label = info[@"label"];

            NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:label
                                                          action:@selector(toggleDisplay:)
                                                   keyEquivalent:@""];
            item.target = self;
            item.representedObject = displayIDNum;
            item.state = [self.selectedDisplayIDs containsObject:displayIDNum] ? NSControlStateValueOn : NSControlStateValueOff;
            [menu addItem:item];
        }
    } else {
        NSMenuItem *none = [[NSMenuItem alloc] initWithTitle:@"No high-refresh displays found"
                                                      action:nil
                                               keyEquivalent:@""];
        none.enabled = NO;
        [menu addItem:none];
    }

    [menu addItem:NSMenuItem.separatorItem];
    [menu addItemWithTitle:@"Quit Throttle to 60hz"
                   action:@selector(terminate:)
            keyEquivalent:@"q"];

    self.statusItem.menu = menu;
}

// Returns display info for all active displays that support at least one mode > 60hz
- (NSArray<NSDictionary *> *)displaysWithRefreshRateAbove:(double)threshold {
    CGDirectDisplayID displays[8];
    uint32_t displayCount = 0;
    CGGetActiveDisplayList(8, displays, &displayCount);

    NSMutableArray *result = [NSMutableArray array];

    for (uint32_t i = 0; i < displayCount; i++) {
        CGDirectDisplayID d = displays[i];

        double maxHz = 0;
        CFArrayRef allModes = CGDisplayCopyAllDisplayModes(d, NULL);
        for (CFIndex j = 0; j < CFArrayGetCount(allModes); j++) {
            CGDisplayModeRef mode = (CGDisplayModeRef)CFArrayGetValueAtIndex(allModes, j);
            double hz = CGDisplayModeGetRefreshRate(mode);
            if (hz > maxHz) maxHz = hz;
        }
        CFRelease(allModes);

        if (maxHz <= threshold) continue;

        CGDisplayModeRef current = CGDisplayCopyDisplayMode(d);
        size_t w = CGDisplayModeGetWidth(current);
        size_t h = CGDisplayModeGetHeight(current);
        double currentHz = CGDisplayModeGetRefreshRate(current);
        CGDisplayModeRelease(current);

        NSString *type = CGDisplayIsBuiltin(d) ? @"Built-in" : @"External";
        NSString *label = [NSString stringWithFormat:@"%@ (%zux%zu, up to %.0fhz, now %.0fhz)",
                           type, w, h, maxHz, currentHz];

        [result addObject:@{
            @"id":    @(d),
            @"label": label,
        }];
    }

    return result;
}

- (void)toggleDisplay:(NSMenuItem *)sender {
    NSNumber *displayIDNum = sender.representedObject;
    if ([self.selectedDisplayIDs containsObject:displayIDNum]) {
        [self.selectedDisplayIDs removeObject:displayIDNum];
    } else {
        [self.selectedDisplayIDs addObject:displayIDNum];
    }
    // Persist
    [NSUserDefaults.standardUserDefaults setObject:self.selectedDisplayIDs.allObjects
                                            forKey:kSelectedDisplaysKey];
    // Rebuild so checkmarks update
    [self rebuildMenu];
}

#pragma mark - Screensaver Events

- (void)screensaverDidStart:(NSNotification *)notification {
    NSLog(@"detectscreensaver: screensaver activated");
    for (NSNumber *displayIDNum in self.selectedDisplayIDs) {
        [self setRefreshRate:60 forDisplay:displayIDNum.unsignedIntValue];
    }
}

- (void)screensaverDidStop:(NSNotification *)notification {
    NSLog(@"detectscreensaver: screensaver deactivated");
    for (NSNumber *displayIDNum in self.selectedDisplayIDs) {
        [self restoreMaxRefreshRateForDisplay:displayIDNum.unsignedIntValue];
    }
}

#pragma mark - Display Mode Switching

// Switches the display to the closest mode matching targetHz at the current pixel resolution
- (void)setRefreshRate:(double)targetHz forDisplay:(CGDirectDisplayID)displayID {
    CGDisplayModeRef currentMode = CGDisplayCopyDisplayMode(displayID);
    size_t pixelW = CGDisplayModeGetPixelWidth(currentMode);
    size_t pixelH = CGDisplayModeGetPixelHeight(currentMode);
    CGDisplayModeRelease(currentMode);

    CFArrayRef allModes = CGDisplayCopyAllDisplayModes(displayID, NULL);
    CGDisplayModeRef bestMode = NULL;
    double bestDiff = DBL_MAX;

    for (CFIndex i = 0; i < CFArrayGetCount(allModes); i++) {
        CGDisplayModeRef mode = (CGDisplayModeRef)CFArrayGetValueAtIndex(allModes, i);
        if (CGDisplayModeGetPixelWidth(mode) != pixelW) continue;
        if (CGDisplayModeGetPixelHeight(mode) != pixelH) continue;
        double hz   = CGDisplayModeGetRefreshRate(mode);
        double diff = fabs(hz - targetHz);
        if (diff < bestDiff) {
            bestDiff = diff;
            bestMode = mode;
        }
    }

    if (bestMode) {
        double hz = CGDisplayModeGetRefreshRate(bestMode);
        NSLog(@"detectscreensaver: display %u → %.0fhz", displayID, hz);
        CGError err = CGDisplaySetDisplayMode(displayID, bestMode, NULL);
        if (err != kCGErrorSuccess) {
            NSLog(@"detectscreensaver: CGDisplaySetDisplayMode failed (error %d)", err);
        }
    } else {
        NSLog(@"detectscreensaver: no mode found for %.0fhz on display %u", targetHz, displayID);
    }

    CFRelease(allModes);
}

// Restores the display to its highest available refresh rate at the current pixel resolution
- (void)restoreMaxRefreshRateForDisplay:(CGDirectDisplayID)displayID {
    CGDisplayModeRef currentMode = CGDisplayCopyDisplayMode(displayID);
    size_t pixelW = CGDisplayModeGetPixelWidth(currentMode);
    size_t pixelH = CGDisplayModeGetPixelHeight(currentMode);
    CGDisplayModeRelease(currentMode);

    CFArrayRef allModes = CGDisplayCopyAllDisplayModes(displayID, NULL);
    CGDisplayModeRef bestMode = NULL;
    double bestHz = -1;

    for (CFIndex i = 0; i < CFArrayGetCount(allModes); i++) {
        CGDisplayModeRef mode = (CGDisplayModeRef)CFArrayGetValueAtIndex(allModes, i);
        if (CGDisplayModeGetPixelWidth(mode) != pixelW) continue;
        if (CGDisplayModeGetPixelHeight(mode) != pixelH) continue;
        double hz = CGDisplayModeGetRefreshRate(mode);
        if (hz > bestHz) {
            bestHz = hz;
            bestMode = mode;
        }
    }

    if (bestMode) {
        NSLog(@"detectscreensaver: display %u → %.0fhz (restored)", displayID, bestHz);
        CGError err = CGDisplaySetDisplayMode(displayID, bestMode, NULL);
        if (err != kCGErrorSuccess) {
            NSLog(@"detectscreensaver: CGDisplaySetDisplayMode failed (error %d)", err);
        }
    }

    CFRelease(allModes);
}

#pragma mark - App Lifecycle

- (void)applicationWillTerminate:(NSNotification *)aNotification {
    [[NSDistributedNotificationCenter defaultCenter] removeObserver:self];
}

- (BOOL)applicationSupportsSecureRestorableState:(NSApplication *)app {
    return YES;
}

@end
