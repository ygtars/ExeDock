// Finder önizlemesi: .exe dosyasının içindeki logoyu gösterir. Dosyayı yalnız okur, çalıştırmaz.
// Dosyalar güvenilmez: her okuma sınır denetiminden geçer.
#import <Cocoa/Cocoa.h>
#import <QuickLookThumbnailing/QuickLookThumbnailing.h>
typedef struct { const uint8_t* b; uint64_t n; } D;
static uint32_t u16(D d, uint64_t o) { return o + 2 <= d.n ? d.b[o] | d.b[o + 1] << 8 : 0; }
static uint32_t u32(D d, uint64_t o) { return u16(d, o) | u16(d, o + 2) << 16; }
typedef struct { D d; uint64_t rs, sec; uint32_t ns; } PE;
static uint64_t ofset(PE* p, uint32_t rva) { for (uint32_t i = 0; i < p->ns; i++) { uint64_t s = p->sec + 40ull * i; uint32_t va = u32(p->d, s + 12), raw = u32(p->d, s + 16); if (rva >= va && rva - va < raw) return (uint64_t)u32(p->d, s + 20) + rva - va; } return 0; }
// Dizinde kimliği id olan (id<0: ilk) girdinin değeri
static uint32_t bul(PE* p, uint32_t dizin, int id) { uint64_t o = p->rs + dizin; uint32_t n = u16(p->d, o + 12) + u16(p->d, o + 14); if (n > 8192) return 0; for (uint32_t i = 0; i < n; i++) { uint64_t e = o + 16 + 8ull * i; if (e + 8 > p->d.n) return 0; if (id < 0 || u32(p->d, e) == (uint32_t)id) return u32(p->d, e + 4); } return 0; }
static D kaynak(PE* p, int tur, int id) { D bos = { 0 }; uint32_t a = bul(p, 0, tur); if (!(a >> 31)) return bos; a = bul(p, a & 0x7fffffff, id); if (!(a >> 31)) return bos; a = bul(p, a & 0x7fffffff, -1); if (!a || a >> 31) return bos;
  uint64_t o = ofset(p, u32(p->d, p->rs + a)); uint32_t n = u32(p->d, p->rs + a + 4); if (!o || !n || o + n > p->d.n) return bos; return (D){ p->d.b + o, n }; }
NSImage* exe_simgesi(NSURL* u) {
  NSData* f = [NSData dataWithContentsOfURL:u options:NSDataReadingMappedAlways error:nil]; PE p = { { f.bytes, f.length } }; if (u16(p.d, 0) != 0x5A4D) return nil;
  uint64_t h = u32(p.d, 60); if (u32(p.d, h) != 0x4550) return nil; p.ns = u16(p.d, h + 6); if (p.ns > 96) return nil; uint64_t opt = h + 24; p.sec = opt + u16(p.d, h + 20);
  uint32_t rva = u32(p.d, opt + (u16(p.d, opt) == 0x20b ? 112 : 96) + 16); if (!rva || !(p.rs = ofset(&p, rva))) return nil;
  D g = kaynak(&p, 14, -1); uint32_t n = u16(g, 4), eniyi = 0, puan = 0; for (uint32_t i = 0; i < n && 6 + 14ull * (i + 1) <= g.n; i++) { uint64_t e = 6 + 14ull * i; uint32_t w = g.b[e] ?: 256, s = w * 100 + u16(g, e + 6); if (s >= puan) { puan = s; eniyi = i + 1; } }
  if (!eniyi) return nil; uint64_t e = 6 + 14ull * (eniyi - 1); D r = kaynak(&p, 3, u16(g, e + 12)); if (!r.n) return nil;
  NSMutableData* ico = [NSMutableData dataWithBytes:(uint8_t[]){ 0, 0, 1, 0, 1, 0 } length:6]; [ico appendBytes:g.b + e length:8]; uint32_t q[2] = { (uint32_t)r.n, 22 }; [ico appendBytes:q length:8]; [ico appendBytes:r.b length:r.n];
  NSBitmapImageRep* b = [NSBitmapImageRep imageRepWithData:ico]; if (!b || b.pixelsWide < 1) return nil; b.size = NSMakeSize(b.pixelsWide, b.pixelsHigh); NSImage* i = [[NSImage alloc] initWithSize:b.size]; [i addRepresentation:b]; return i;
}
#ifdef DENE
int main(int c, char** v) { @autoreleasepool { NSImage* i = exe_simgesi([NSURL fileURLWithPath:@(v[1])]); if (!i) { puts("simge yok"); return 1; } printf("%.0fx%.0f\n", i.size.width, i.size.height); [[(NSBitmapImageRep*)i.representations[0] representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:@(v[2]) atomically:YES]; } return 0; }
#else
@interface Onizleme : QLThumbnailProvider @end
@implementation Onizleme
- (void)provideThumbnailForFileRequest:(QLFileThumbnailRequest*)r completionHandler:(void (^)(QLThumbnailReply*, NSError*))bitti {
  NSImage* i = exe_simgesi(r.fileURL); if (!i) { bitti(nil, [NSError errorWithDomain:@"io.github.ygtars.exedock" code:1 userInfo:nil]); return; }
  CGFloat k = MIN(r.maximumSize.width, r.maximumSize.height); NSSize s = NSMakeSize(k, k);
  bitti([QLThumbnailReply replyWithContextSize:s currentContextDrawingBlock:^BOOL{ NSGraphicsContext.currentContext.imageInterpolation = NSImageInterpolationHigh; [i drawInRect:NSMakeRect(0, 0, k, k)]; return YES; }], nil);
}
@end
#endif
