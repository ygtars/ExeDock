// Çekirdek: Windows'a tek bağlantıyı tutar, pencereleri ilgili programın yüzüne dağıtır. Dock'ta görünmez.
// Kullanım: Cekirdek --port 13389 --sertifika <sha256 hex> --bilgisayar <ad> --klavye <hex>   (parola stdin'den)
#import "ortak.h"
#import <CommonCrypto/CommonDigest.h>
#include <signal.h>
#include <freerdp/freerdp.h>
#include <freerdp/client.h>
#include <freerdp/client/cmdline.h>
#include <freerdp/client/channels.h>
#include <freerdp/client/rail.h>
#include <freerdp/client/cliprdr.h>
#include <freerdp/channels/channels.h>
#include <freerdp/channels/cliprdr.h>
#include <freerdp/gdi/gdi.h>
#include <freerdp/gdi/gfx.h>
#include <freerdp/client/rdpgfx.h>
#include <freerdp/channels/rdpgfx.h>
#include <freerdp/window.h>
#include <freerdp/rail.h>
#include <freerdp/codec/color.h>
#include <freerdp/scancode.h>
#include <winpr/synch.h>
#include <winpr/user.h>

typedef struct { rdpClientContext common; } Ctx;
typedef struct { rdpPointer base; void* veri; } NxPtr;
static freerdp* inst; static RailClientContext* rail; static CliprdrClientContext* clip; static CGFloat S = 2; static NSString* beklenen; static volatile BOOL bitti, bagli; static NSInteger panoSayac; static dispatch_queue_t girdi;
#define INP (inst->context->input)
#define KAYIT(...) do { if (getenv("NX_LOG")) NSLog(__VA_ARGS__); } while (0)
static NSMutableDictionary *pens, *yuzler, *kuyruk, *ikonlar; static NSMutableSet* aciliyor; static NSDictionary* sonImlec; static UINT32 sonEtkin; // hepsi ana kuyrukta
static NSMutableDictionary* bellekler; // k -> [adres, boy, shm adı]; @synchronized ile
static void bellek_birak(NSNumber* k) { NSArray* b = bellekler[k]; if (b) { munmap([b[0] pointerValue], [b[1] longValue]); shm_unlink([b[2] UTF8String]); [bellekler removeObjectForKey:k]; } }
static NSString* genelYuz(void) { return [DESTEK stringByAppendingPathComponent:@"Windows Program.app"]; }
static NSString* rail_str(const RAIL_UNICODE_STRING* s) { return s->length ? [[NSString alloc] initWithBytes:s->string length:s->length encoding:NSUTF16LittleEndianStringEncoding] : @""; }

static void gonder(NSString* yuz, NSDictionary* m) { NSNumber* f = yuzler[yuz]; dispatch_queue_t q = kuyruk[yuz]; if (f && q) dispatch_async(q, ^{ yaz(f.intValue, m); }); }
static NSString* yuz_sec(NSString* exe) { // Windows programı -> Mac uygulaması
  exe = exe.lowercaseString; NSString *son = [exe componentsSeparatedByString:@"\\"].lastObject, *ad = nil, *klasor = nil; if (!son.length) return genelYuz();
  for (NSString* n in [[NSFileManager.defaultManager contentsOfDirectoryAtPath:UYGULAMALAR error:nil] sortedArrayUsingSelector:@selector(compare:)]) {
    NSString* a = [UYGULAMALAR stringByAppendingPathComponent:n]; NSString* h = [[NSString stringWithContentsOfFile:[a stringByAppendingPathComponent:@"Contents/Resources/hedef"] encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSData* d = h ? [[NSData alloc] initWithBase64EncodedString:h options:0] : nil; h = d ? [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding].lowercaseString : nil; if (!h.length) continue;
    if ([h isEqual:exe]) { if (yuzler[a] || aciliyor.count == 0 || !ad) ad = a; if (yuzler[a]) return a; continue; }
    NSRange r = [h rangeOfString:@"\\" options:NSBackwardsSearch]; NSString* k = r.length ? [h substringToIndex:NSMaxRange(r)] : nil;
    if (!ad && [[h componentsSeparatedByString:@"\\"].lastObject isEqual:son]) ad = a;
    if (!klasor && k.length > 4 && ![k hasPrefix:@"c:\\windows\\"] && [exe hasPrefix:k]) klasor = a; }
  return ad ?: klasor ?: genelYuz();
}
static void yuz_ac(NSString* y);
// Yüz kapandığı anda (ör. kurulum ekran değiştirirken) yeni pencere geldiyse sahipsiz kalmasın: yüzü yeniden aç
static void yasat(NSString* y) { if (yuzler[y]) return; for (NSDictionary* p in pens.allValues) { UINT32 st = (UINT32)L(p, @"stil"), ex = (UINT32)L(p, @"ex");
  BOOL acilir = (st & WS_CAPTION) != WS_CAPTION && ((ex & (WS_EX_TOOLWINDOW|WS_EX_NOACTIVATE|WS_EX_TOPMOST)) || L(p, @"sahip")) && !(ex & WS_EX_APPWINDOW);
  if ([p[@"yuz"] isEqual:y] && !acilir && L(p, @"durum") && L(p, @"w") > 2 && L(p, @"h") > 2) { KAYIT(@"yeniden %@", y); yuz_ac(y); return; } } }
static void yuz_ac(NSString* y) { if (yuzler[y] || [aciliyor containsObject:y]) return; [aciliyor addObject:y]; NSWorkspaceOpenConfiguration* c = [NSWorkspaceOpenConfiguration configuration]; c.arguments = @[@"--bagla"];
  [NSWorkspace.sharedWorkspace openApplicationAtURL:[NSURL fileURLWithPath:y] configuration:c completionHandler:^(NSRunningApplication* a, NSError* e) { if (e) NSLog(@"yuz acilamadi %@", e); }];
  dispatch_after(dispatch_time(0, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ if (![aciliyor containsObject:y]) return; [aciliyor removeObject:y]; yasat(y); }); }
static void dagit(NSNumber* k) {
  NSMutableDictionary* p = pens[k]; if (!p || [p[@"ad"] isEqual:@"nx-bekle"]) return; NSString* y = p[@"yuz"]; // nx-bekle: bağlantıyı açık tutan görünmez pencere
  if (!y) { NSMutableDictionary* s = pens[p[@"sahip"]]; if (s[@"yuz"]) y = s[@"yuz"]; else if (p[@"exe"]) y = yuz_sec(p[@"exe"]);
    if (!y) { if (L(p, @"w") < 1 || L(p, @"h") < 1 || !L(p, @"durum") || p[@"soruldu"]) return; p[@"soruldu"] = @YES; UINT32 w = k.unsignedIntValue; dispatch_async(girdi, ^{ RAIL_GET_APPID_REQ_ORDER o = { w }; if (rail) (void)rail->ClientGetAppIdRequest(rail, &o); });
      dispatch_after(dispatch_time(0, 1500 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ if (pens[k] == p && !p[@"yuz"]) { p[@"yuz"] = genelYuz(); dagit(k); } }); return; }
    p[@"yuz"] = y; KAYIT(@"pencere %@ '%@' exe=%@ -> %@", k, p[@"ad"], p[@"exe"], y.lastPathComponent);
    for (NSNumber* o in pens.allKeys) if (o != k && [pens[o][@"sahip"] isEqual:k] && !pens[o][@"yuz"]) dagit(o); }
  if (!yuzler[y]) { yuz_ac(y); return; }
  NSMutableDictionary* m = [NSMutableDictionary dictionaryWithObject:@"pencere" forKey:@"t"]; m[@"k"] = k; for (NSString* a in @[@"ad", @"stil", @"ex", @"sahip", @"x", @"y", @"w", @"h", @"durum"]) m[a] = p[a]; gonder(y, m);
  if (!p[@"verildi"]) { p[@"verildi"] = @YES; if (p[@"ikon"]) gonder(y, p[@"ikon"]); if (p[@"resim"]) gonder(y, p[@"resim"]); }
}
static void girdi_isle(NSString* y, NSDictionary* m) {
  NSString* t = m[@"t"]; UINT32 k = (UINT32)L(m, @"k");
  if ([t isEqual:@"fare"]) { UINT16 f = L(m, @"f"), a = L(m, @"x"), b = L(m, @"y"); dispatch_async(girdi, ^{ if (bagli) (void)freerdp_input_send_mouse_event(INP, f, a, b); }); }
  else if ([t isEqual:@"tus"]) { DWORD s = (DWORD)L(m, @"s"); BOOL b = L(m, @"b") != 0; dispatch_async(girdi, ^{ if (bagli) (void)freerdp_input_send_keyboard_event_ex(INP, b, FALSE, s); }); }
  else if ([t isEqual:@"yazi"]) { NSString* s = m[@"s"]; dispatch_async(girdi, ^{ if (!bagli) return; for (NSUInteger i = 0; i < s.length; i++) { unichar c = [s characterAtIndex:i]; (void)freerdp_input_send_unicode_keyboard_event(INP, 0, c); (void)freerdp_input_send_unicode_keyboard_event(INP, KBD_FLAGS_RELEASE, c); } }); }
  else if ([t isEqual:@"komut"]) { UINT16 c = L(m, @"c"); KAYIT(@"komut %u %x", k, c); dispatch_async(girdi, ^{ RAIL_SYSCOMMAND_ORDER o = { k, c }; if (rail) (void)rail->ClientSystemCommand(rail, &o); }); }
  else if ([t isEqual:@"etkin"]) { BOOL a = L(m, @"a") != 0; void (^g)(void) = ^{ dispatch_async(girdi, ^{ RAIL_ACTIVATE_ORDER o = { k, a }; if (rail) (void)rail->ClientActivate(rail, &o); }); };
    if (a) { sonEtkin = k; g(); } else dispatch_after(dispatch_time(0, 150 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ if (sonEtkin == k) { sonEtkin = 0; g(); } }); }
  else if ([t isEqual:@"ac"]) { NSString* p = m[@"yol"]; if (!p.length || [p containsString:@"\""]) return; NSString* a = [NSString stringWithFormat:@"C:\\nx\\ac.vbs \"%@\"", p];
    dispatch_async(girdi, ^{ RAIL_EXEC_ORDER e = { 0, "C:\\Windows\\System32\\wscript.exe", "", a.UTF8String }; if (rail) (void)rail->ClientExecute(rail, &e); }); }
}
static void dinle(void) {
  struct sockaddr_un a = adres(); unlink(a.sun_path); int s = socket(AF_UNIX, SOCK_STREAM, 0); if (bind(s, (struct sockaddr*)&a, sizeof a) || chmod(a.sun_path, 0600) || listen(s, 16)) { perror("soket"); exit(6); }
  [NSThread detachNewThreadWithBlock:^{ for (;;) { int f = accept(s, NULL, NULL); if (f < 0) continue; uid_t u; gid_t g; if (getpeereid(f, &u, &g) || u != getuid()) { close(f); continue; }
    [NSThread detachNewThreadWithBlock:^{ NSDictionary* m = oku(f); NSString* y = [m[@"t"] isEqual:@"merhaba"] ? m[@"app"] : nil; if (!y) { close(f); return; }
      ANA( yuzler[y] = @(f); kuyruk[y] = dispatch_queue_create("yuz", DISPATCH_QUEUE_SERIAL); [aciliyor removeObject:y]; if (sonImlec) gonder(y, sonImlec); for (NSNumber* k in pens.allKeys) if ([pens[k][@"yuz"] isEqual:y]) { [pens[k] removeObjectForKey:@"verildi"]; dagit(k); } );
      for (;;) @autoreleasepool { NSDictionary* g = oku(f); if (!g) break; ANA( girdi_isle(y, g); ); }
      ANA( if ([yuzler[y] intValue] == f) { [yuzler removeObjectForKey:y]; [kuyruk removeObjectForKey:y]; } dispatch_after(dispatch_time(0, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ close(f); yasat(y); }); ); }]; } }];
}

static BOOL win_order(rdpContext* c, const WINDOW_ORDER_INFO* oi, const WINDOW_STATE_ORDER* st) {
  UINT32 f = oi->fieldFlags; NSNumber* k = @(oi->windowId); NSMutableDictionary* d = [NSMutableDictionary new];
  if (f & WINDOW_ORDER_FIELD_TITLE) d[@"ad"] = rail_str(&st->titleInfo); if (f & WINDOW_ORDER_FIELD_OWNER) d[@"sahip"] = @(st->ownerWindowId); if (f & WINDOW_ORDER_FIELD_STYLE) { d[@"stil"] = @(st->style); d[@"ex"] = @(st->extendedStyle); }
  if (f & WINDOW_ORDER_FIELD_WND_OFFSET) { d[@"x"] = @(st->windowOffsetX); d[@"y"] = @(st->windowOffsetY); } if (f & WINDOW_ORDER_FIELD_WND_SIZE) { d[@"w"] = @(st->windowWidth); d[@"h"] = @(st->windowHeight); } if (f & WINDOW_ORDER_FIELD_SHOW) d[@"durum"] = @(st->showState);
  ANA( NSMutableDictionary* p = pens[k]; if (!p) p = pens[k] = [@{@"ad": @"", @"stil": @0, @"ex": @0, @"sahip": @0, @"x": @0, @"y": @0, @"w": @0, @"h": @0, @"durum": @0} mutableCopy]; [p addEntriesFromDictionary:d]; dagit(k); ); return TRUE;
}
static BOOL win_delete(rdpContext* c, const WINDOW_ORDER_INFO* oi) { NSNumber* k = @(oi->windowId); ANA( NSDictionary* p = pens[k]; if (p[@"yuz"]) gonder(p[@"yuz"], @{@"t": @"sil", @"k": k}); KAYIT(@"silindi %@", k); @synchronized (bellekler) { bellek_birak(k); } [pens removeObjectForKey:k]; ); return TRUE; }
static void ikon_ver(NSNumber* k, NSDictionary* i) { NSMutableDictionary* p = pens[k]; if (!p || (p[@"ikon"] && L(p[@"ikon"], @"w") > L(i, @"w"))) return; NSMutableDictionary* m = [i mutableCopy]; m[@"t"] = @"ikon"; m[@"k"] = k; p[@"ikon"] = m; if (p[@"yuz"]) gonder(p[@"yuz"], m); }
static BOOL win_icon(rdpContext* c, const WINDOW_ORDER_INFO* o, const WINDOW_ICON_ORDER* w) { const ICON_INFO* i = w->iconInfo; if (!i || !i->width || i->width > 512 || i->height > 512) return TRUE; NSMutableData* d = [NSMutableData dataWithLength:(size_t)i->width * i->height * 4];
  if (!freerdp_image_copy_from_icon_data(d.mutableBytes, PIXEL_FORMAT_RGBA32, i->width * 4, 0, 0, (UINT16)i->width, (UINT16)i->height, i->bitsColor, (UINT16)i->cbBitsColor, i->bitsMask, (UINT16)i->cbBitsMask, i->colorTable, (UINT16)i->cbColorTable, i->bpp)) return TRUE;
  NSDictionary* m = @{@"w": @(i->width), @"h": @(i->height), @"d": d}; NSNumber *k = @(o->windowId), *a = @((i->cacheId << 16) | i->cacheEntry); ANA( ikonlar[a] = m; ikon_ver(k, m); ); return TRUE; }
static BOOL win_cicon(rdpContext* c, const WINDOW_ORDER_INFO* o, const WINDOW_CACHED_ICON_ORDER* i) { NSNumber *k = @(o->windowId), *a = @((i->cachedIcon.cacheId << 16) | i->cachedIcon.cacheEntry); ANA( if (ikonlar[a]) ikon_ver(k, ikonlar[a]); ); return TRUE; }
static BOOL nt_state(rdpContext* c, const WINDOW_ORDER_INFO* o, const NOTIFY_ICON_STATE_ORDER* n) { return TRUE; }
static BOOL nt_del(rdpContext* c, const WINDOW_ORDER_INFO* o) { return TRUE; }
static BOOL mon(rdpContext* c, const WINDOW_ORDER_INFO* o, const MONITORED_DESKTOP_ORDER* m) {
  static BOOL basladi; if ((o->fieldFlags & WINDOW_ORDER_FIELD_DESKTOP_ARC_COMPLETED) && !basladi && rail) { basladi = YES; fprintf(stderr, "HAZIR\n"); return client_rail_server_start_cmd(rail) == CHANNEL_RC_OK; } return TRUE; }
static BOOL nonmon(rdpContext* c, const WINDOW_ORDER_INFO* o) { return TRUE; }

static BOOL desk_resize(rdpContext* c) { return gdi_resize(c->gdi, freerdp_settings_get_uint32(c->settings, FreeRDP_DesktopWidth), freerdp_settings_get_uint32(c->settings, FreeRDP_DesktopHeight)); }


static void imlec_ver(NSDictionary* m) { ANA( sonImlec = m; for (NSString* y in yuzler.allKeys) gonder(y, m); ); }
static BOOL ptr_new(rdpContext* c, rdpPointer* p) { NSMutableData* d = [NSMutableData dataWithLength:(size_t)p->width * p->height * 4];
  if (!freerdp_image_copy_from_pointer_data(d.mutableBytes, PIXEL_FORMAT_RGBA32, p->width * 4, 0, 0, p->width, p->height, p->xorMaskData, p->lengthXorMask, p->andMaskData, p->lengthAndMask, p->xorBpp, &c->gdi->palette)) return TRUE;
  ((NxPtr*)p)->veri = (void*)CFBridgingRetain(@{@"t": @"imlec", @"w": @(p->width), @"h": @(p->height), @"hx": @(p->xPos), @"hy": @(p->yPos), @"d": d}); return TRUE; }
static void ptr_free(rdpContext* c, rdpPointer* p) { NxPtr* q = (NxPtr*)p; if (q->veri) CFRelease(q->veri); q->veri = NULL; }
static BOOL ptr_set(rdpContext* c, rdpPointer* p) { NSDictionary* m = (__bridge NSDictionary*)((NxPtr*)p)->veri; if (m) imlec_ver(m); return TRUE; }
static BOOL ptr_null(rdpContext* c) { return TRUE; }
static BOOL ptr_def(rdpContext* c) { imlec_ver(@{@"t": @"imlec", @"w": @0, @"h": @0}); return TRUE; }
static BOOL ptr_pos(rdpContext* c, UINT32 x, UINT32 y) { return TRUE; }
static UINT r_exec(RailClientContext* r, const RAIL_EXEC_RESULT_ORDER* e) { NSLog(@"exec sonucu %u", e->execResult); return CHANNEL_RC_OK; }
static UINT r_sys(RailClientContext* r, const RAIL_SYSPARAM_ORDER* s) { return CHANNEL_RC_OK; }
static UINT r_move(RailClientContext* r, const RAIL_LOCALMOVESIZE_ORDER* m) { if (getenv("NX_LOG")) NSLog(@"movesize %d tip %u", m->isMoveSizeStart, m->moveSizeType); return CHANNEL_RC_OK; }
static UINT r_mm(RailClientContext* r, const RAIL_MINMAXINFO_ORDER* m) { return CHANNEL_RC_OK; }
static UINT r_lang(RailClientContext* r, const RAIL_LANGBAR_INFO_ORDER* l) { return CHANNEL_RC_OK; }
static NSString* genis(const WCHAR* w, size_t n) { size_t i = 0; while (i < n && w[i]) i++; return [[NSString alloc] initWithBytes:w length:i * 2 encoding:NSUTF16LittleEndianStringEncoding] ?: @""; }
static void kimlik(UINT32 w, NSString* e) { NSNumber* k = @(w); KAYIT(@"kimlik %@ = %@", k, e); ANA( NSMutableDictionary* p = pens[k]; if (p && !p[@"yuz"] && e.length) { p[@"exe"] = e; dagit(k); } ); }
static UINT r_app(RailClientContext* r, const RAIL_GET_APPID_RESP_ORDER* a) { kimlik(a->windowId, genis(a->applicationId, ARRAYSIZE(a->applicationId))); return CHANNEL_RC_OK; }
static UINT r_appx(RailClientContext* r, const RAIL_GET_APPID_RESP_EX* a) { kimlik(a->windowID, genis(a->processImageName, ARRAYSIZE(a->processImageName))); return CHANNEL_RC_OK; }
static void pano_duyur(void) { dispatch_async(girdi, ^{ if (!clip) return; CLIPRDR_FORMAT f = { CF_UNICODETEXT, NULL }; CLIPRDR_FORMAT_LIST l = { 0 }; l.common.msgType = CB_FORMAT_LIST; l.numFormats = 1; l.formats = &f; (void)clip->ClientFormatList(clip, &l); }); }
static UINT c_ready(CliprdrClientContext* c, const CLIPRDR_MONITOR_READY* m) {
  CLIPRDR_GENERAL_CAPABILITY_SET g = { CB_CAPSTYPE_GENERAL, 12, CB_CAPS_VERSION_2, CB_USE_LONG_FORMAT_NAMES }; CLIPRDR_CAPABILITIES k = { 0 }; k.cCapabilitiesSets = 1; k.capabilitySets = (CLIPRDR_CAPABILITY_SET*)&g;
  (void)c->ClientCapabilities(c, &k); pano_duyur(); return CHANNEL_RC_OK; }
static UINT c_caps(CliprdrClientContext* c, const CLIPRDR_CAPABILITIES* m) { return CHANNEL_RC_OK; }
static UINT c_list(CliprdrClientContext* c, const CLIPRDR_FORMAT_LIST* l) {
  CLIPRDR_FORMAT_LIST_RESPONSE r = { 0 }; r.common.msgType = CB_FORMAT_LIST_RESPONSE; r.common.msgFlags = CB_RESPONSE_OK; (void)c->ClientFormatListResponse(c, &r);
  for (UINT32 i = 0; i < l->numFormats; i++) if (l->formats[i].formatId == CF_UNICODETEXT) { CLIPRDR_FORMAT_DATA_REQUEST q = { 0 }; q.common.msgType = CB_FORMAT_DATA_REQUEST; q.requestedFormatId = CF_UNICODETEXT; return c->ClientFormatDataRequest(c, &q); }
  return CHANNEL_RC_OK; }
static UINT c_listr(CliprdrClientContext* c, const CLIPRDR_FORMAT_LIST_RESPONSE* l) { return CHANNEL_RC_OK; }
static UINT c_req(CliprdrClientContext* c, const CLIPRDR_FORMAT_DATA_REQUEST* q) {
  __block NSString* s = nil; if (q->requestedFormatId == CF_UNICODETEXT) dispatch_sync(dispatch_get_main_queue(), ^{ s = [NSPasteboard.generalPasteboard stringForType:NSPasteboardTypeString]; });
  CLIPRDR_FORMAT_DATA_RESPONSE r = { 0 }; r.common.msgType = CB_FORMAT_DATA_RESPONSE; NSMutableData* d = nil;
  if (s) { s = [[s stringByReplacingOccurrencesOfString:@"\r\n" withString:@"\n"] stringByReplacingOccurrencesOfString:@"\n" withString:@"\r\n"]; d = [[s dataUsingEncoding:NSUTF16LittleEndianStringEncoding] mutableCopy]; [d increaseLengthBy:2]; r.common.msgFlags = CB_RESPONSE_OK; r.common.dataLen = (UINT32)d.length; r.requestedFormatData = d.bytes; } else r.common.msgFlags = CB_RESPONSE_FAIL;
  return c->ClientFormatDataResponse(c, &r); }
static UINT c_resp(CliprdrClientContext* c, const CLIPRDR_FORMAT_DATA_RESPONSE* r) {
  if (!(r->common.msgFlags & CB_RESPONSE_OK) || r->common.dataLen < 2) return CHANNEL_RC_OK;
  NSString* s = [[NSString alloc] initWithBytes:r->requestedFormatData length:r->common.dataLen & ~1u encoding:NSUTF16LittleEndianStringEncoding]; NSRange z = [s rangeOfString:@"\0"]; if (z.length) s = [s substringToIndex:z.location]; s = [s stringByReplacingOccurrencesOfString:@"\r\n" withString:@"\n"];
  ANA( NSPasteboard* p = NSPasteboard.generalPasteboard; [p clearContents]; [p setString:s forType:NSPasteboardTypeString]; panoSayac = p.changeCount; ); return CHANNEL_RC_OK; }


static UINT g_pencere(RdpgfxClientContext* g, gdiGfxSurface* y) {
  NSNumber* k = @((UINT32)y->windowId); size_t w = MIN(y->width, y->mappedWidth ? y->mappedWidth : y->width), h = MIN(y->height, y->mappedHeight ? y->mappedHeight : y->height), a = y->scanline, boy = a * h; if (!w || !h) return CHANNEL_RC_OK;
  const RECTANGLE_16* e = region16_extents(&y->invalidRegion); size_t ust = e ? MIN(e->top, h) : 0, alt = e ? MIN(e->bottom, h) : h; if (alt <= ust) { ust = 0; alt = h; } region16_clear(&y->invalidRegion);
  BOOL saydam = FreeRDPColorHasAlpha(y->format); NSString* n;
  @synchronized (bellekler) { NSArray* b = bellekler[k];
    if (!b || [b[1] longValue] != boy) { static int no; bellek_birak(k); n = [NSString stringWithFormat:@"/nx.%d.%d", getpid(), ++no]; int s = shm_open(n.UTF8String, O_RDWR|O_CREAT|O_EXCL, 0600); if (s < 0) return CHANNEL_RC_OK; if (ftruncate(s, boy)) { close(s); return CHANNEL_RC_OK; }
      void* m = mmap(NULL, boy, PROT_READ|PROT_WRITE, MAP_SHARED, s, 0); close(s); if (m == MAP_FAILED) return CHANNEL_RC_OK; b = bellekler[k] = @[[NSValue valueWithPointer:m], @(boy), n]; ust = 0; alt = h; }
    n = b[2]; memcpy((BYTE*)[b[0] pointerValue] + ust * a, y->data + ust * a, (alt - ust) * a); }
  ANA( NSMutableDictionary* p = pens[k]; if (!p) p = pens[k] = [@{@"ad": @"", @"stil": @0, @"ex": @0, @"sahip": @0, @"x": @0, @"y": @0, @"w": @0, @"h": @0, @"durum": @0} mutableCopy];
    p[@"resim"] = @{@"t": @"resim", @"k": k, @"n": n, @"w": @(w), @"h": @(h), @"a": @(a), @"saydam": @(saydam)}; if (p[@"verildi"]) gonder(p[@"yuz"], p[@"resim"]); ); return CHANNEL_RC_OK;
}
static void kanal(void* x, const ChannelConnectedEventArgs* e) {
  if (getenv("NX_LOG")) NSLog(@"kanal %s", e->name);
  if (!strcmp(e->name, RAIL_SVC_CHANNEL_NAME)) { RailClientContext* r = e->pInterface; r->custom = inst->context; r->ServerExecuteResult = r_exec; r->ServerSystemParam = r_sys; r->ServerLocalMoveSize = r_move; r->ServerMinMaxInfo = r_mm; r->ServerLanguageBarInfo = r_lang; r->ServerGetAppIdResponse = r_app; r->ServerGetAppidResponseExtended = r_appx; rail = r; }
  else if (!strcmp(e->name, CLIPRDR_SVC_CHANNEL_NAME)) { CliprdrClientContext* c = e->pInterface; c->MonitorReady = c_ready; c->ServerCapabilities = c_caps; c->ServerFormatList = c_list; c->ServerFormatListResponse = c_listr; c->ServerFormatDataRequest = c_req; c->ServerFormatDataResponse = c_resp; clip = c; }
  else { freerdp_client_OnChannelConnectedEventHandler(x, e); if (!strcmp(e->name, RDPGFX_DVC_CHANNEL_NAME)) ((RdpgfxClientContext*)e->pInterface)->UpdateWindowFromSurface = g_pencere; }
}
static void kanal_son(void* x, const ChannelDisconnectedEventArgs* e) { if (!strcmp(e->name, RAIL_SVC_CHANNEL_NAME)) rail = NULL; else if (!strcmp(e->name, CLIPRDR_SVC_CHANNEL_NAME)) clip = NULL; else freerdp_client_OnChannelDisconnectedEventHandler(x, e); }

static int sertifika(freerdp* i, const BYTE* data, size_t len, const char* host, UINT16 port, DWORD flags) {
  NSString* pem = [[NSString alloc] initWithBytes:data length:len encoding:NSUTF8StringEncoding]; NSRange a = [pem rangeOfString:@"-----BEGIN CERTIFICATE-----"], b = [pem rangeOfString:@"-----END CERTIFICATE-----"]; if (!a.length || !b.length) return 0;
  NSData* der = [[NSData alloc] initWithBase64EncodedString:[pem substringWithRange:NSMakeRange(NSMaxRange(a), b.location - NSMaxRange(a))] options:NSDataBase64DecodingIgnoreUnknownCharacters];
  unsigned char h[32]; CC_SHA256(der.bytes, (CC_LONG)der.length, h); NSMutableString* s = [NSMutableString new]; for (int k = 0; k < 32; k++) [s appendFormat:@"%02x", h[k]];
  if ([s isEqualToString:beklenen]) return 1; NSLog(@"sertifika uymuyor, bağlanılmadı"); return 0;
}
static BOOL pre(freerdp* i) { (void)PubSub_SubscribeChannelConnected(i->context->pubSub, kanal); (void)PubSub_SubscribeChannelDisconnected(i->context->pubSub, kanal_son); return TRUE; }
static BOOL post(freerdp* i) {
  if (!gdi_init(i, PIXEL_FORMAT_BGRX32)) return FALSE; rdpContext* c = i->context; rdpUpdate* u = c->update; u->DesktopResize = desk_resize;
  rdpWindowUpdate* w = u->window; w->WindowCreate = win_order; w->WindowUpdate = win_order; w->WindowDelete = win_delete; w->WindowIcon = win_icon; w->WindowCachedIcon = win_cicon; w->NotifyIconCreate = nt_state; w->NotifyIconUpdate = nt_state; w->NotifyIconDelete = nt_del; w->MonitoredDesktop = mon; w->NonMonitoredDesktop = nonmon;
  rdpPointer p = { 0 }; p.size = sizeof(NxPtr); p.New = ptr_new; p.Free = ptr_free; p.Set = ptr_set; p.SetNull = ptr_null; p.SetDefault = ptr_def; p.SetPosition = ptr_pos; graphics_register_pointer(c->graphics, &p); return TRUE;
}
static void postdis(freerdp* i) { bagli = NO; dispatch_sync(girdi, ^{}); }
static BOOL g_init(void) { return TRUE; } static void g_un(void) {}
static BOOL cl_new(freerdp* i, rdpContext* c) { i->PreConnect = pre; i->PostConnect = post; i->PostDisconnect = postdis; i->VerifyX509Certificate = sertifika; return TRUE; }
static void cl_free(freerdp* i, rdpContext* c) {}


@interface Pano : NSObject @end
@implementation Pano
- (void)bak:(NSTimer*)t { NSInteger c = NSPasteboard.generalPasteboard.changeCount; if (c != panoSayac) { panoSayac = c; if (yuzler.count && [NSPasteboard.generalPasteboard stringForType:NSPasteboardTypeString]) pano_duyur(); } }
@end
int main(int argc, char** argv) { @autoreleasepool {
  signal(SIGPIPE, SIG_IGN); int port = 13389; const char* bilgisayar = "EXEDOCK"; UINT32 klavye = 0x409; for (int i = 1; i + 1 < argc; i += 2) { if (!strcmp(argv[i], "--port")) port = atoi(argv[i + 1]); if (!strcmp(argv[i], "--bilgisayar")) bilgisayar = argv[i + 1]; if (!strcmp(argv[i], "--klavye")) klavye = (UINT32)strtoul(argv[i + 1], NULL, 16); if (!strcmp(argv[i], "--sertifika")) beklenen = @(argv[i + 1]).lowercaseString; }
  char par[256] = { 0 }; if (!fgets(par, sizeof par, stdin) || beklenen.length != 64) { fprintf(stderr, "parola veya sertifika yok\n"); return 2; } par[strcspn(par, "\r\n")] = 0;
  NSApplication* app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyProhibited; pens = [NSMutableDictionary new]; bellekler = [NSMutableDictionary new]; yuzler = [NSMutableDictionary new]; kuyruk = [NSMutableDictionary new]; ikonlar = [NSMutableDictionary new]; aciliyor = [NSMutableSet new];
  girdi = dispatch_queue_create("girdi", DISPATCH_QUEUE_SERIAL); panoSayac = NSPasteboard.generalPasteboard.changeCount; [NSTimer scheduledTimerWithTimeInterval:0.4 target:[Pano new] selector:@selector(bak:) userInfo:nil repeats:YES]; NSScreen* e = NSScreen.screens[0]; S = e.backingScaleFactor;
  RDP_CLIENT_ENTRY_POINTS ep = { 0 }; ep.Size = sizeof ep; ep.Version = RDP_CLIENT_INTERFACE_VERSION; ep.GlobalInit = g_init; ep.GlobalUninit = g_un; ep.ContextSize = sizeof(Ctx); ep.ClientNew = cl_new; ep.ClientFree = cl_free;
  rdpContext* c = freerdp_client_context_new(&ep); if (!c) return 3; inst = c->instance; rdpSettings* s = c->settings; BOOL ok = TRUE;
#define STR(k, v) ok = ok && freerdp_settings_set_string(s, FreeRDP_##k, v)
#define U32(k, v) ok = ok && freerdp_settings_set_uint32(s, FreeRDP_##k, v)
#define BL(k, v) ok = ok && freerdp_settings_set_bool(s, FreeRDP_##k, v)
  STR(ServerHostname, "127.0.0.1"); U32(ServerPort, port); STR(Username, "test"); STR(Domain, bilgisayar); STR(Password, par); memset(par, 0, sizeof par);
  U32(DesktopWidth, e.frame.size.width * S); U32(DesktopHeight, e.frame.size.height * S); U32(ColorDepth, 32); U32(DesktopScaleFactor, S * 100); U32(DeviceScaleFactor, S > 1 ? 180 : 100); U32(KeyboardLayout, klavye);
  BL(ExternalCertificateManagement, TRUE); BL(NlaSecurity, TRUE); BL(TlsSecurity, FALSE); BL(RdpSecurity, FALSE); BL(SupportGraphicsPipeline, TRUE); BL(RemoteFxCodec, TRUE); BL(FastPathOutput, TRUE); BL(FrameMarkerCommandEnabled, TRUE); BL(SurfaceFrameMarkerEnabled, TRUE);
  BL(UnicodeInput, TRUE); BL(RedirectClipboard, TRUE); BL(RedirectDrives, FALSE); BL(RedirectPrinters, FALSE); BL(AudioPlayback, FALSE); BL(AudioCapture, FALSE); BL(SoftwareGdi, TRUE); U32(ConnectionType, CONNECTION_TYPE_LAN); BL(NetworkAutoDetect, FALSE); BL(AllowFontSmoothing, TRUE);
  BL(RemoteApplicationMode, TRUE); U32(RemoteApplicationSupportLevel, 0xE5); STR(RemoteApplicationProgram, "C:\\Windows\\System32\\wscript.exe"); STR(RemoteApplicationCmdLine, "C:\\nx\\bekle.vbs"); STR(RemoteApplicationName, "ExeDock"); BL(RemoteAppLanguageBarSupported, TRUE); BL(Workarea, TRUE); BL(DisableWallpaper, TRUE); BL(DisableMenuAnims, TRUE); BL(DisableFullWindowDrag, FALSE);
  if (getenv("NX_RFX")) BL(RemoteFxCodec, atoi(getenv("NX_RFX"))); if (getenv("NX_GFX")) BL(SupportGraphicsPipeline, atoi(getenv("NX_GFX")));
  if (getenv("NX_W")) { U32(DesktopWidth, atoi(getenv("NX_W"))); U32(DesktopHeight, atoi(getenv("NX_H"))); }
  freerdp_performance_flags_make(s);
  if (!ok) { fprintf(stderr, "ayar hatası\n"); return 4; }
  [NSThread detachNewThreadWithBlock:^{
    if (!freerdp_connect(inst)) { UINT32 h = freerdp_get_last_error(c); fprintf(stderr, "bağlanamadı: %s\n", freerdp_get_last_error_string(h)); exit(5); }
    bagli = YES; dinle(); HANDLE hs[MAXIMUM_WAIT_OBJECTS];
    while (!freerdp_shall_disconnect_context(c)) { @autoreleasepool { DWORD n = freerdp_get_event_handles(c, hs, MAXIMUM_WAIT_OBJECTS); if (!n || WaitForMultipleObjects(n, hs, FALSE, 1000) == WAIT_FAILED) break; if (!freerdp_check_event_handles(c)) break; } }
    fprintf(stderr, "koptu: %s\n", freerdp_get_last_error_string(freerdp_get_last_error(c))); bagli = NO; (void)freerdp_disconnect(inst); exit(0);
  }];
  [app run]; } return 0; }
