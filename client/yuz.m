// Yüz: bir Windows programının Mac uygulaması. Pencereleri çizer, girdiyi çekirdeğe yollar.
#import "ortak.h"
#include <freerdp/input.h>
#include <freerdp/window.h>
#include <freerdp/rail.h>
#include <freerdp/scancode.h>
#include <signal.h>
static int fd = -1; static CGFloat S = 2, H = 0; static dispatch_queue_t girdi; static NSCursor* imlec; static NSMutableDictionary* pencereler; static BOOL genel, gordu, cikiyor; static NSString* program;
static NSMutableSet* basili; static NSEventModifierFlags sonMod;
static void yolla(NSDictionary* m) { dispatch_async(girdi, ^{ if (fd >= 0) yaz(fd, m); }); }
static void mouse(UINT16 f) { NSPoint p = NSEvent.mouseLocation; yolla(@{@"t": @"fare", @"f": @(f), @"x": @((int)MAX(0, p.x * S)), @"y": @((int)MAX(0, (H - p.y) * S))}); }
static void tus(DWORD sc, BOOL down) { if (sc) yolla(@{@"t": @"tus", @"s": @(sc), @"b": @(down)}); }
static void unicode(NSString* s) { yolla(@{@"t": @"yazi", @"s": s}); }
static void komut(UINT32 k, int c) { yolla(@{@"t": @"komut", @"k": @(k), @"c": @(c)}); }
static void etkin(UINT32 k, BOOL a) { yolla(@{@"t": @"etkin", @"k": @(k), @"a": @(a)}); }
@interface Gor : NSView @end
@interface Pen : NSPanel
@property UINT32 kimlik, durum; @property BOOL acilir; @property (strong) NSString* shm; @property (strong) NSDictionary* son; @property BOOL kirli; @property size_t rw, rh; @property double yeniBoy; @property (strong) NSImage* ikon; @property void* bellek; @property size_t boy;
@end
static DWORD sc_mac(unsigned short k) {
  static const UINT8 t[128] = { // mac keycode -> set1 scancode
    [0]=0x1E,[1]=0x1F,[2]=0x20,[3]=0x21,[4]=0x23,[5]=0x22,[6]=0x2C,[7]=0x2D,[8]=0x2E,[9]=0x2F,[10]=0x56,[11]=0x30,[12]=0x10,[13]=0x11,[14]=0x12,[15]=0x13,[16]=0x15,[17]=0x14,
    [18]=2,[19]=3,[20]=4,[21]=5,[22]=7,[23]=6,[24]=0x0D,[25]=0x0A,[26]=8,[27]=0x0C,[28]=9,[29]=0x0B,[30]=0x1B,[31]=0x18,[32]=0x16,[33]=0x1A,[34]=0x17,[35]=0x19,[36]=0x1C,[37]=0x26,[38]=0x24,[39]=0x28,[40]=0x25,[41]=0x27,[42]=0x2B,[43]=0x33,[44]=0x35,[45]=0x31,[46]=0x32,[47]=0x34,[48]=0x0F,[49]=0x39,[50]=0x29,[51]=0x0E,[53]=0x01,
    [65]=0x53,[67]=0x37,[69]=0x4E,[78]=0x4A,[82]=0x52,[83]=0x4F,[84]=0x50,[85]=0x51,[86]=0x4B,[87]=0x4C,[88]=0x4D,[89]=0x47,[91]=0x48,[92]=0x49,
    [122]=0x3B,[120]=0x3C,[99]=0x3D,[118]=0x3E,[96]=0x3F,[97]=0x40,[98]=0x41,[100]=0x42,[101]=0x43,[109]=0x44,[103]=0x57,[111]=0x58 };
  switch (k) { case 123: return RDP_SCANCODE_LEFT; case 124: return RDP_SCANCODE_RIGHT; case 125: return RDP_SCANCODE_DOWN; case 126: return RDP_SCANCODE_UP;
    case 115: return RDP_SCANCODE_HOME; case 119: return RDP_SCANCODE_END; case 116: return RDP_SCANCODE_PRIOR; case 121: return RDP_SCANCODE_NEXT; case 117: return RDP_SCANCODE_DELETE; case 114: return RDP_SCANCODE_INSERT; case 76: return RDP_SCANCODE_RETURN_KP; case 75: return RDP_SCANCODE_DIVIDE; }
  return k < 128 ? t[k] : 0;
}
static void modlar(NSEventModifierFlags f) {
  struct { NSEventModifierFlags m; DWORD s; } t[] = { {NSEventModifierFlagShift, RDP_SCANCODE_LSHIFT}, {NSEventModifierFlagControl|NSEventModifierFlagCommand, RDP_SCANCODE_LCONTROL}, {NSEventModifierFlagOption, 0} };
  for (int i = 0; i < 2; i++) { BOOL a = (f & t[i].m) != 0, b = (sonMod & t[i].m) != 0; if (a != b) tus(t[i].s, a); }
  sonMod = f;
}

@implementation Gor
- (BOOL)acceptsFirstMouse:(NSEvent*)e { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)isFlipped { return YES; }
- (void)updateTrackingAreas { [super updateTrackingAreas]; for (NSTrackingArea* a in self.trackingAreas.copy) [self removeTrackingArea:a];
  [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:self.bounds options:NSTrackingMouseMoved|NSTrackingActiveAlways|NSTrackingInVisibleRect|NSTrackingCursorUpdate owner:self userInfo:nil]]; }
- (void)cursorUpdate:(NSEvent*)e { [imlec set]; }
- (void)mouseMoved:(NSEvent*)e { mouse(PTR_FLAGS_MOVE); }
- (void)mouseDragged:(NSEvent*)e { mouse(PTR_FLAGS_MOVE); }
- (void)rightMouseDragged:(NSEvent*)e { mouse(PTR_FLAGS_MOVE); }
- (void)mouseDown:(NSEvent*)e { mouse(PTR_FLAGS_DOWN|PTR_FLAGS_BUTTON1); }
- (void)mouseUp:(NSEvent*)e { mouse(PTR_FLAGS_BUTTON1); }
- (void)rightMouseDown:(NSEvent*)e { mouse(PTR_FLAGS_DOWN|PTR_FLAGS_BUTTON2); }
- (void)rightMouseUp:(NSEvent*)e { mouse(PTR_FLAGS_BUTTON2); }
- (void)otherMouseDown:(NSEvent*)e { mouse(PTR_FLAGS_DOWN|PTR_FLAGS_BUTTON3); }
- (void)otherMouseUp:(NSEvent*)e { mouse(PTR_FLAGS_BUTTON3); }
- (void)scrollWheel:(NSEvent*)e {
  static CGFloat bx, by; CGFloat k = e.hasPreciseScrollingDeltas ? 3 : 40; by += e.scrollingDeltaY * k; bx -= e.scrollingDeltaX * k;
  int y = MAX(-255, MIN(255, (int)by)), x = MAX(-255, MIN(255, (int)bx));
  if (abs(y) >= 12) { by -= y; mouse(PTR_FLAGS_WHEEL | (y < 0 ? PTR_FLAGS_WHEEL_NEGATIVE | (0x100 + y) : y)); }
  if (abs(x) >= 12) { bx -= x; mouse(PTR_FLAGS_HWHEEL | (x < 0 ? PTR_FLAGS_WHEEL_NEGATIVE | (0x100 + x) : x)); }
}
- (void)flagsChanged:(NSEvent*)e { if (e.keyCode == 57) { tus(RDP_SCANCODE_CAPSLOCK, YES); tus(RDP_SCANCODE_CAPSLOCK, NO); return; } modlar(e.modifierFlags); }
- (void)keyDown:(NSEvent*)e {
  NSString* c = e.characters; unichar u = c.length ? [c characterAtIndex:0] : 0; BOOL komut = (e.modifierFlags & (NSEventModifierFlagCommand|NSEventModifierFlagControl)) != 0;
  BOOL yazi = !komut && u >= 0x20 && u != 0x7F && !(u >= 0xF700 && u <= 0xF8FF);
  if (yazi || (!komut && !c.length)) { [self interpretKeyEvents:@[e]]; return; }
  DWORD s = sc_mac(e.keyCode); [basili addObject:@(e.keyCode)]; tus(s, YES);
}
- (void)insertText:(id)s { unicode([s isKindOfClass:NSAttributedString.class] ? [s string] : s); }
- (void)doCommandBySelector:(SEL)s {}
- (void)keyUp:(NSEvent*)e { if ([basili containsObject:@(e.keyCode)]) { [basili removeObject:@(e.keyCode)]; tus(sc_mac(e.keyCode), NO); } }
- (BOOL)performKeyEquivalent:(NSEvent*)e {
  if (e.type != NSEventTypeKeyDown || !(e.modifierFlags & NSEventModifierFlagCommand) || self.window != NSApp.keyWindow) return NO;
  NSString* c = e.charactersIgnoringModifiers.lowercaseString; if ([@[@"q", @"w", @"m", @"h"] containsObject:c]) return NO;
  DWORD s = sc_mac(e.keyCode); modlar(e.modifierFlags); tus(s, YES); tus(s, NO); return YES;
}
@end


@interface Yon : NSObject <NSApplicationDelegate, NSWindowDelegate> @end
static Yon* yon;
@implementation Pen
- (BOOL)canBecomeKeyWindow { return !self.acilir; }
- (BOOL)canBecomeMainWindow { return !self.acilir; }
- (NSRect)constrainFrameRect:(NSRect)r toScreen:(NSScreen*)s { return r; }
- (void)performClose:(id)s { komut(self.kimlik, SC_CLOSE); }
- (void)performMiniaturize:(id)s { komut(self.kimlik, SC_MINIMIZE); }
- (BOOL)validateMenuItem:(NSMenuItem*)m { return YES; }
- (void)birak { if (self.bellek) munmap(self.bellek, self.boy); self.bellek = NULL; }
- (void)dealloc { if (_bellek) munmap(_bellek, _boy); }
@end
static NSArray* anaPencereler(void) { NSMutableArray* a = [NSMutableArray new]; for (Pen* p in pencereler.allValues) if (!p.acilir && p.durum != WINDOW_HIDE && p.frame.size.width > 1) [a addObject:p]; return a; }
static void bitti_mi(void) { if (!gordu) return; dispatch_after(dispatch_time(0, 1500 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ if (!anaPencereler().count) exit(0); }); }
static void hata(NSString* m) { [NSApp activateIgnoringOtherApps:YES]; NSAlert* a = [NSAlert new]; a.messageText = @"ExeDock"; a.informativeText = m; [a runModal]; exit(1); }

// Pencere boyu ile eldeki görüntü uyuşmuyorsa (boyutlandırma sırasında) eski görüntüyü esnet
static void olcek(Pen* p) { CGSize f = p.frame.size; BOOL uyar = !p.rw || (fabs(p.rw / S - f.width) < 6 && fabs(p.rh / S - f.height) < 6); [CATransaction begin]; [CATransaction setDisableActions:YES]; p.contentView.layer.contentsGravity = uyar ? kCAGravityTopLeft : kCAGravityResize; [CATransaction commit]; }
static void pencere(NSDictionary* m) {
  NSNumber* k = m[@"k"]; Pen* p = pencereler[k]; UINT32 stil = (UINT32)L(m, @"stil"), ex = (UINT32)L(m, @"ex"), sahip = (UINT32)L(m, @"sahip"), durum = (UINT32)L(m, @"durum");
  if (!p) { p = [[Pen alloc] initWithContentRect:NSMakeRect(0, 0, 10, 10) styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskMiniaturizable backing:NSBackingStoreBuffered defer:NO];
    p.kimlik = k.unsignedIntValue; p.releasedWhenClosed = NO; p.hidesOnDeactivate = NO; p.floatingPanel = NO; p.becomesKeyOnlyIfNeeded = NO; p.acceptsMouseMovedEvents = YES; p.delegate = yon; p.animationBehavior = NSWindowAnimationBehaviorNone; p.hasShadow = YES; p.opaque = NO; p.backgroundColor = NSColor.clearColor;
    Gor* g = [Gor new]; g.wantsLayer = YES; g.layerContentsRedrawPolicy = NSViewLayerContentsRedrawNever; g.layer.contentsGravity = kCAGravityTopLeft; g.layer.contentsScale = S; p.contentView = g; [p makeFirstResponder:g]; pencereler[k] = p; }
  BOOL ac = (stil & WS_CAPTION) != WS_CAPTION && ((ex & (WS_EX_TOOLWINDOW|WS_EX_NOACTIVATE|WS_EX_TOPMOST)) || sahip) && !(ex & WS_EX_APPWINDOW);
  if (ac != p.acilir) { p.acilir = ac; p.styleMask = NSWindowStyleMaskBorderless | (ac ? NSWindowStyleMaskNonactivatingPanel : NSWindowStyleMaskMiniaturizable); p.level = ac ? NSPopUpMenuWindowLevel : NSNormalWindowLevel; }
  NSString* ad = m[@"ad"]; if (![p.title isEqualToString:ad]) p.title = ad; p.durum = durum;
  if (!ac && ad.length && durum != WINDOW_HIDE) [NSApp changeWindowsItem:p title:ad filename:NO];
  if (durum == WINDOW_HIDE || L(m, @"w") < 1 || L(m, @"h") < 1) { [p orderOut:nil]; bitti_mi(); return; }
  if (durum == WINDOW_SHOW_MINIMIZED) { if (!p.miniaturized) [p miniaturize:nil]; return; }
  if (p.miniaturized) [p deminiaturize:nil];
  NSRect f = NSMakeRect(L(m, @"x") / S, H - (L(m, @"y") + L(m, @"h")) / S, L(m, @"w") / S, L(m, @"h") / S); if (!NSEqualRects(f, p.frame)) { [p setFrame:f display:NO]; olcek(p); }
  if (!p.visible) { if (ac) [p orderFrontRegardless]; else { gordu = YES; [NSApp activateIgnoringOtherApps:YES]; [p makeKeyAndOrderFront:nil]; } }
}
static void ciz(Pen* p) {
  p.kirli = NO; NSDictionary* m = p.son; if (!m) return; size_t w = L(m, @"w"), h = L(m, @"h"), a = L(m, @"a"); NSString* n = m[@"n"];
  if (![n isEqualToString:p.shm]) { [p birak]; int s = shm_open(n.UTF8String, O_RDONLY, 0); if (s < 0) return; void* b = mmap(NULL, a * h, PROT_READ, MAP_SHARED, s, 0); close(s); if (b == MAP_FAILED) return; p.bellek = b; p.boy = a * h; p.shm = n; }
  if (p.rw && (p.rw != w || p.rh != h)) { // yeni yüzey henüz boyanmadıysa eskisini göstermeye devam et
    double z = CACurrentMediaTime(); if (!p.yeniBoy) p.yeniBoy = z; const uint32_t* b = p.bellek; size_t t = a / 4; int bos = 0; for (int i = 1; i <= 3; i++) for (int j = 1; j <= 3; j++) bos += (b[(h * i / 4) * t + w * j / 4] & 0xFFFFFF) == 0;
    if (bos >= 5 && z - p.yeniBoy < 0.25) { p.kirli = YES; dispatch_after(dispatch_time(0, 30 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ ciz(p); }); return; } }
  p.yeniBoy = 0; BOOL boyut = p.rw != w || p.rh != h; p.rw = w; p.rh = h;
  NSData* d = [NSData dataWithBytes:p.bellek length:MIN(p.boy, a * h)]; CGDataProviderRef v = CGDataProviderCreateWithCFData((__bridge CFDataRef)d); static CGColorSpaceRef cs; if (!cs) cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
  CGImageRef im = CGImageCreate(w, h, 8, 32, a, cs, kCGBitmapByteOrder32Little | (L(m, @"saydam") ? kCGImageAlphaPremultipliedFirst : kCGImageAlphaNoneSkipFirst), v, NULL, NO, kCGRenderingIntentDefault);
  [CATransaction begin]; [CATransaction setDisableActions:YES]; p.contentView.layer.contents = (__bridge id)im; [CATransaction commit]; CGImageRelease(im); CGDataProviderRelease(v); if (boyut) { olcek(p); [p invalidateShadow]; }
}
static void resim(NSDictionary* m) { Pen* p = pencereler[m[@"k"]]; if (!p) return; p.son = m; if (p.kirli) return; p.kirli = YES; dispatch_after(dispatch_time(0, 6 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ ciz(p); }); }
static NSImage* rgba(NSDictionary* m, CGFloat o) { int w = (int)L(m, @"w"), h = (int)L(m, @"h"); NSData* d = m[@"d"]; if (w < 1 || h < 1 || d.length < (size_t)w * h * 4) return nil;
  NSBitmapImageRep* b = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:w pixelsHigh:h bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bitmapFormat:NSBitmapFormatAlphaNonpremultiplied bytesPerRow:w * 4 bitsPerPixel:32]; memcpy(b.bitmapData, d.bytes, (size_t)w * h * 4);
  b.size = NSMakeSize(w / o, h / o); NSImage* i = [[NSImage alloc] initWithSize:b.size]; [i addRepresentation:b]; return i; }
static void isle(NSDictionary* m) {
  NSString* t = m[@"t"];
  if ([t isEqual:@"pencere"]) pencere(m); else if ([t isEqual:@"resim"]) resim(m);
  else if ([t isEqual:@"sil"]) { Pen* p = pencereler[m[@"k"]]; p.delegate = nil; [p close]; [pencereler removeObjectForKey:m[@"k"]]; bitti_mi(); }
  else if ([t isEqual:@"imlec"]) { NSImage* i = rgba(m, S); imlec = i ? [[NSCursor alloc] initWithImage:i hotSpot:NSMakePoint(L(m, @"hx") / S, L(m, @"hy") / S)] : NSCursor.arrowCursor; if (NSApp.active) [imlec set]; }
  else if ([t isEqual:@"ikon"] && genel) { NSImage* i = rgba(m, 1); if (i) { Pen* p = pencereler[m[@"k"]]; p.ikon = i; if (p && (p.keyWindow || anaPencereler().count < 2)) NSApp.applicationIconImage = i; } }
}
static void baslat(BOOL yeni) { if (yeni && program) yolla(@{@"t": @"ac", @"yol": program}); }
static BOOL baglan(void) { struct sockaddr_un a = adres(); int s = socket(AF_UNIX, SOCK_STREAM, 0); if (connect(s, (struct sockaddr*)&a, sizeof a)) { close(s); return NO; } fd = s; return YES; }
@implementation Yon
- (void)windowDidBecomeKey:(NSNotification*)n { Pen* p = n.object; etkin(p.kimlik, YES); if (genel && p.ikon) NSApp.applicationIconImage = p.ikon; }
- (void)windowDidResignKey:(NSNotification*)n { modlar(0); for (NSNumber* k in basili) tus(sc_mac(k.unsignedShortValue), NO); [basili removeAllObjects]; UINT32 k = [(Pen*)n.object kimlik]; ANA( if (!NSApp.keyWindow) etkin(k, NO); ); }
- (void)windowDidDeminiaturize:(NSNotification*)n { Pen* p = n.object; if (p.durum == WINDOW_SHOW_MINIMIZED) komut(p.kimlik, SC_RESTORE); }
- (BOOL)applicationShouldHandleReopen:(NSApplication*)a hasVisibleWindows:(BOOL)v { if (!v && !anaPencereler().count) baslat(YES); return YES; }
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication*)a { NSArray* p = anaPencereler(); if (!p.count || cikiyor) return NSTerminateNow; for (Pen* x in p) komut(x.kimlik, SC_CLOSE); return NSTerminateCancel; }
- (void)applicationWillFinishLaunching:(NSNotification*)n {
  BOOL yeni = ![NSProcessInfo.processInfo.arguments containsObject:@"--bagla"];
  [NSThread detachNewThreadWithBlock:^{
    if (!baglan()) {
      NSTask* t = [NSTask new]; t.executableURL = [NSURL fileURLWithPath:[DESTEK stringByAppendingPathComponent:@"exedock.sh"]]; t.arguments = @[@"baglan"]; NSPipe* e = [NSPipe new]; t.standardError = e; t.standardOutput = NSFileHandle.fileHandleWithNullDevice; t.standardInput = NSFileHandle.fileHandleWithNullDevice;
      if (![t launchAndReturnError:nil]) { ANA( hata(T(@"ExeDock.app was not found in Applications.", @"ExeDock uygulaması bulunamadı.")); ); return; } NSData* d = [e.fileHandleForReading readDataToEndOfFile]; [t waitUntilExit];
      BOOL ok = NO; for (int i = 0; i < 20 && !(ok = baglan()); i++) usleep(200000); if (!ok) { NSString* m = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding]; ANA( hata(m.length ? m : T(@"Could not connect to Windows.", @"Windows'a bağlanılamadı.")); ); return; }
    }
    yolla(@{@"t": @"merhaba", @"app": NSBundle.mainBundle.bundlePath}); baslat(yeni);
    for (;;) @autoreleasepool { NSDictionary* m = oku(fd); if (!m) break; ANA( isle(m); ); }
    ANA( exit(0); );
  }];
  dispatch_after(dispatch_time(0, 120 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ if (!gordu) exit(0); });
  // İlk pencere gelene kadar "açılıyor" kal: Dock simgesi zıplamaya devam eder
  NSDate* son = [NSDate dateWithTimeIntervalSinceNow:90]; while (!gordu && son.timeIntervalSinceNow > 0) [NSRunLoop.mainRunLoop runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
  ANA( [NSApp activateIgnoringOtherApps:YES]; Pen* p = anaPencereler().firstObject; if (p && !NSApp.keyWindow) [p makeKeyAndOrderFront:nil]; );
}
@end
int main(int argc, char** argv) { @autoreleasepool {
  signal(SIGPIPE, SIG_IGN); NSBundle* b = NSBundle.mainBundle; NSString* y = [NSString stringWithContentsOfFile:[b pathForResource:@"yol" ofType:nil] encoding:NSUTF8StringEncoding error:nil];
  NSData* d = y ? [[NSData alloc] initWithBase64EncodedString:y options:NSDataBase64DecodingIgnoreUnknownCharacters] : nil; program = d ? [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] : nil; genel = !program;
  NSApplication* app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular; yon = [Yon new]; app.delegate = yon; NSString* ad = [b objectForInfoDictionaryKey:@"CFBundleName"] ?: @"Windows";
  NSMenu* m = [NSMenu new]; NSMenuItem* a = [m addItemWithTitle:@"" action:nil keyEquivalent:@""]; NSMenu* am = [NSMenu new]; [am addItemWithTitle:[NSString stringWithFormat:T(@"Hide %@", @"%@ Gizle"), ad] action:@selector(hide:) keyEquivalent:@"h"]; [am addItemWithTitle:[NSString stringWithFormat:T(@"Quit %@", @"%@ Kapat"), ad] action:@selector(terminate:) keyEquivalent:@"q"]; a.submenu = am;
  NSMenuItem* c = [m addItemWithTitle:T(@"Window", @"Pencere") action:nil keyEquivalent:@""]; NSMenu* bm = [[NSMenu alloc] initWithTitle:T(@"Window", @"Pencere")]; [bm addItemWithTitle:T(@"Minimize", @"Küçült") action:@selector(performMiniaturize:) keyEquivalent:@"m"]; [bm addItemWithTitle:T(@"Close", @"Kapat") action:@selector(performClose:) keyEquivalent:@"w"]; c.submenu = bm; app.mainMenu = m; app.windowsMenu = bm;
  pencereler = [NSMutableDictionary new]; basili = [NSMutableSet new]; imlec = NSCursor.arrowCursor; girdi = dispatch_queue_create("girdi", DISPATCH_QUEUE_SERIAL); NSScreen* e = NSScreen.screens[0]; S = e.backingScaleFactor; H = e.frame.size.height; [app run]; } return 0; }
