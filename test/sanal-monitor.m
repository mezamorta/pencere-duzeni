// Geçici sanal monitör (özel API CGVirtualDisplay). Süreç kapanınca monitör de çıkar. Kullanım: sanal-monitor <seri no> <en> <boy>
#import <Cocoa/Cocoa.h>
@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned)w height:(unsigned)h refreshRate:(double)r;
@end
@interface CGVirtualDisplaySettings : NSObject
@property(nonatomic, strong) NSArray *modes; @property(nonatomic) unsigned hiDPI;
@end
@interface CGVirtualDisplayDescriptor : NSObject
@property(nonatomic, strong) dispatch_queue_t queue; @property(nonatomic, strong) NSString *name;
@property(nonatomic) unsigned maxPixelsWide, maxPixelsHigh, productID, vendorID, serialNum; @property(nonatomic) CGSize sizeInMillimeters;
@end
@interface CGVirtualDisplay : NSObject
@property(nonatomic, readonly) CGDirectDisplayID displayID;
- (instancetype)initWithDescriptor:(id)d; - (BOOL)applySettings:(id)s;
@end
int main(int c, char **v) { @autoreleasepool {
  unsigned seri = c > 1 ? atoi(v[1]) : 1, w = c > 2 ? atoi(v[2]) : 1920, h = c > 3 ? atoi(v[3]) : 1080;
  CGVirtualDisplayDescriptor *d = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
  d.queue = dispatch_get_main_queue(); d.name = [NSString stringWithFormat:@"Deneme %u", seri];
  d.maxPixelsWide = w; d.maxPixelsHigh = h; d.sizeInMillimeters = CGSizeMake(600, 340); d.productID = 0x1234; d.vendorID = 0x3456; d.serialNum = seri;
  CGVirtualDisplay *g = [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:d];
  CGVirtualDisplaySettings *s = [NSClassFromString(@"CGVirtualDisplaySettings") new]; s.hiDPI = 0;
  s.modes = @[[[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:w height:h refreshRate:60]];
  BOOL ok = [g applySettings:s];
  printf("sanal monitor id=%u ok=%d\n", g.displayID, ok); fflush(stdout);
  if (!ok || !g.displayID) return 1;
  [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:180]];   // unutulursa kendiliğinden çıkar
  (void)g; } return 0; }
