// Çekirdek (RDP bağlantısı) ile yüzler (her programın Mac uygulaması) arasındaki ortak parçalar
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <fcntl.h>
#define ANA(...) dispatch_async(dispatch_get_main_queue(), ^{ __VA_ARGS__ })
#define UYGULAMALAR (getenv("EXEDOCK_APPS") ? @(getenv("EXEDOCK_APPS")) : @"/Applications/Windows")
// Kullanıcıya görünen yazı: Türkçe Mac'te Türkçe, diğerlerinde İngilizce
#define T(en, tr) ([NSLocale.preferredLanguages.firstObject hasPrefix:@"tr"] ? tr : en)
#define DESTEK @"/Applications/ExeDock.app/Contents/Resources"
static inline NSString* soket_yolu(void) { NSString* d = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/ExeDock"]; [NSFileManager.defaultManager createDirectoryAtPath:d withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions: @0700} error:nil]; return [d stringByAppendingPathComponent:@"soket"]; }
static inline BOOL tam(int fd, void* p, size_t n, BOOL yazma) { char* c = p; while (n) { ssize_t r = yazma ? write(fd, c, n) : read(fd, c, n); if (r < 0 && errno == EINTR) continue; if (r <= 0) return NO; c += r; n -= r; } return YES; }
static inline BOOL yaz(int fd, NSDictionary* m) { NSData* d = [NSPropertyListSerialization dataWithPropertyList:m format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil]; if (!d) return NO; uint32_t n = (uint32_t)d.length; return tam(fd, &n, 4, YES) && tam(fd, (void*)d.bytes, n, YES); }
static inline NSDictionary* oku(int fd) { uint32_t n; if (!tam(fd, &n, 4, NO) || n > (16u << 20)) return nil; NSMutableData* d = [NSMutableData dataWithLength:n]; if (!tam(fd, d.mutableBytes, n, NO)) return nil; id m = [NSPropertyListSerialization propertyListWithData:d options:0 format:NULL error:nil]; return [m isKindOfClass:NSDictionary.class] ? m : nil; }
static inline struct sockaddr_un adres(void) { struct sockaddr_un a = { 0 }; a.sun_family = AF_UNIX; strlcpy(a.sun_path, soket_yolu().fileSystemRepresentation, sizeof a.sun_path); return a; }
#define L(d, k) [(d)[k] longValue]
