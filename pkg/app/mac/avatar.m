#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#include <stdint.h>

int32_t hades_decode_avatar(const uint8_t *bytes, uint64_t length, uint8_t *rgba, uint64_t capacity) {
    const size_t size = 96;
    if (!bytes || !length || length > 262144 || !rgba || capacity != size * size * 4) return 0;

    @autoreleasepool {
        NSData *data = [NSData dataWithBytesNoCopy:(void *)bytes length:(NSUInteger)length freeWhenDone:NO];
        NSDictionary *source_options = @{(__bridge NSString *)kCGImageSourceShouldCache: @NO};
        CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data,
                                                             (__bridge CFDictionaryRef)source_options);
        if (!source) return 0;

        NSDictionary *properties = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source, 0, NULL));
        NSUInteger width = [properties[(__bridge NSString *)kCGImagePropertyPixelWidth] unsignedIntegerValue];
        NSUInteger height = [properties[(__bridge NSString *)kCGImagePropertyPixelHeight] unsignedIntegerValue];
        if (!width || !height || width > 2048 || height > 2048) {
            CFRelease(source);
            return 0;
        }

        NSDictionary *options = @{
            (__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
            (__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform: @YES,
            (__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize: @(size)
        };
        CGImageRef image = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
        CFRelease(source);
        if (!image) return 0;

        CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        CGContextRef context = CGBitmapContextCreate(rgba, size, size, 8, size * 4, space,
                                                      kCGBitmapByteOrder32Big | kCGImageAlphaPremultipliedLast);
        CGColorSpaceRelease(space);
        if (!context) {
            CGImageRelease(image);
            return 0;
        }

        // Flatten transparency for the straight-alpha texture and center-crop the photo.
        CGContextSetRGBFillColor(context, 0.16, 0.16, 0.16, 1);
        CGContextFillRect(context, CGRectMake(0, 0, size, size));
        double w = CGImageGetWidth(image), h = CGImageGetHeight(image);
        double scale = size / (w < h ? w : h);
        w *= scale;
        h *= scale;
        CGContextDrawImage(context, CGRectMake((size - w) / 2, (size - h) / 2, w, h), image);
        CGContextRelease(context);
        CGImageRelease(image);
        return 1;
    }
}
