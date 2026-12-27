// Dosya Windows'a giderken görünen küçük pencere. Satırları stdin'den okur:
//   Y <metin>                belirsiz bekleme        K <gelen> <toplam> <ad>   kopyalama (bayt)
//   A <metin>                program açılıyor; penceresi gelince (en çok 90 sn) kapanır        B   hemen kapan
// Kullanıcı Vazgeç derse 3 koduyla çıkar.
#import <Cocoa/Cocoa.h>
#define T(en, tr) ([NSLocale.preferredLanguages.firstObject hasPrefix:@"tr"] ? tr : en)
static NSPanel* p; static NSTextField *ust, *alt; static NSProgressIndicator* c; static NSButton* v; static BOOL aciliyor; static double bas; static long long basB;
@interface Is : NSObject @end
@implementation Is
- (void)vazgec:(id)s { exit(3); }
@end
static NSSet* pencereler(void) { // ekrandaki Windows programı pencereleri
  NSMutableSet* r = [NSMutableSet new]; for (NSDictionary* w in CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly, kCGNullWindowID))) {
    if ([[NSRunningApplication runningApplicationWithProcessIdentifier:[w[(id)kCGWindowOwnerPID] intValue]].bundleIdentifier hasPrefix:@"io.github.ygtars.exedock."]) [r addObject:w[(id)kCGWindowNumber]]; } return r; }
static void bekle(NSSet* eski) { if (!aciliyor) return; if (![pencereler() isSubsetOfSet:eski]) exit(0); dispatch_after(dispatch_time(0, 300 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ bekle(eski); }); }
static void belirsiz(NSString* m) { ust.stringValue = m; alt.stringValue = @""; c.indeterminate = YES; [c startAnimation:nil]; v.hidden = YES; }
static void satir(NSString* s) {
  if (!s.length) return; unichar t = [s characterAtIndex:0]; NSString* m = s.length > 2 ? [s substringFromIndex:2] : @"";
  if (t == 'B') exit(0);
  if (t == 'Y') belirsiz(m);
  if (t == 'A') { belirsiz(m); aciliyor = YES; bekle(pencereler()); dispatch_after(dispatch_time(0, 90 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ if (aciliyor) exit(0); }); }
  if (t == 'K') { aciliyor = NO; NSArray* a = [m componentsSeparatedByString:@" "]; if (a.count < 3) return; long long g = [a[0] longLongValue], z = MAX(1, [a[1] longLongValue]); g = MIN(g, z); NSString* ad = [[a subarrayWithRange:NSMakeRange(2, a.count - 2)] componentsJoinedByString:@" "];
    double n = CACurrentMediaTime(); if (!bas || g < basB) { bas = n; basB = g; } ust.stringValue = [NSString stringWithFormat:T(@"Copying “%@” to Windows", @"“%@” Windows'a kopyalanıyor"), ad]; v.hidden = NO; [c stopAnimation:nil]; c.indeterminate = NO; c.doubleValue = 100.0 * g / z;
    NSString* k = @""; if (n - bas > 2 && g > basB) { int sn = (int)ceil((z - g) / ((g - basB) / (n - bas))); k = sn >= 60 ? [NSString stringWithFormat:T(@" · about %d min left", @" · yaklaşık %d dk kaldı"), (sn + 59) / 60] : [NSString stringWithFormat:T(@" · %d s left", @" · %d sn kaldı"), sn]; }
    alt.stringValue = [NSString stringWithFormat:@"%.0f / %.0f MB%@", g / 1e6, z / 1e6, k]; }
}
int main(void) { @autoreleasepool {
  NSApplication* app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory; Is* is = [Is new];
  p = [[NSPanel alloc] initWithContentRect:NSMakeRect(0, 0, 420, 118) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO]; p.title = @"ExeDock"; p.level = NSFloatingWindowLevel; p.hidesOnDeactivate = NO; NSView* w = p.contentView;
  ust = [NSTextField labelWithString:@""]; ust.frame = NSMakeRect(20, 84, 380, 18); ust.font = [NSFont systemFontOfSize:13 weight:NSFontWeightMedium]; ust.lineBreakMode = NSLineBreakByTruncatingMiddle;
  c = [[NSProgressIndicator alloc] initWithFrame:NSMakeRect(20, 54, 380, 20)]; c.style = NSProgressIndicatorStyleBar;
  alt = [NSTextField labelWithString:@""]; alt.frame = NSMakeRect(20, 22, 270, 16); alt.font = [NSFont monospacedDigitSystemFontOfSize:11 weight:NSFontWeightRegular]; alt.textColor = NSColor.secondaryLabelColor;
  v = [NSButton buttonWithTitle:T(@"Cancel", @"Vazgeç") target:is action:@selector(vazgec:)]; v.frame = NSMakeRect(310, 13, 96, 30); for (NSView* x in @[ust, c, alt, v]) [w addSubview:x];
  belirsiz(T(@"Connecting to Windows…", @"Windows'a bağlanılıyor…")); [p center]; [p orderFrontRegardless];
  [NSThread detachNewThreadWithBlock:^{ char b[4096]; while (fgets(b, sizeof b, stdin)) { b[strcspn(b, "\n")] = 0; NSString* s = @(b); if (s) dispatch_async(dispatch_get_main_queue(), ^{ satir(s); }); } dispatch_async(dispatch_get_main_queue(), ^{ if (!aciliyor) exit(0); }); }];
  [app run]; } return 0; }
