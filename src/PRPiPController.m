#import "PRPiPController.h"
#import "PRRingView.h"
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>

@interface PRPiPController () <AVPictureInPictureControllerDelegate, AVPictureInPictureSampleBufferPlaybackDelegate>
@property (nonatomic, strong) AVSampleBufferDisplayLayer *displayLayer;
@property (nonatomic, strong, nullable) AVPictureInPictureController *pipController;
@property (nonatomic, strong) PRRingView *offscreenRing;
@property (nonatomic, assign) BOOL isActive;
@property (nonatomic, assign) BOOL prepared;
@property (nonatomic, assign) CMTimebaseRef controlTimebase;
@end

@implementation PRPiPController

- (instancetype)init {
    self = [super init];
    if (self) {
        _displayLayer = [[AVSampleBufferDisplayLayer alloc] init];
        _displayLayer.videoGravity = AVLayerVideoGravityResizeAspect;
        _displayLayer.backgroundColor = [UIColor colorWithRed:0.06 green:0.07 blue:0.09 alpha:1.0].CGColor;
        _displayLayer.opaque = YES;

        _offscreenRing = [[PRRingView alloc] initWithFrame:CGRectMake(0, 0, 460, 460)];
    }
    return self;
}

- (BOOL)isSupported {
    return [AVPictureInPictureController isPictureInPictureSupported];
}

- (void)prepare {
    if (self.prepared) return;
    self.prepared = YES;

    NSError *audioErr = nil;
    AVAudioSession *session = [AVAudioSession sharedInstance];
    [session setCategory:AVAudioSessionCategoryPlayback
             withOptions:AVAudioSessionCategoryOptionMixWithOthers
                   error:&audioErr];
    [session setActive:YES error:&audioErr];

    if (CMTimebaseCreateWithSourceClock(kCFAllocatorDefault, CMClockGetHostTimeClock(), &_controlTimebase) == noErr) {
        CMTimebaseSetTime(_controlTimebase, kCMTimeZero);
        CMTimebaseSetRate(_controlTimebase, 1.0);
        self.displayLayer.controlTimebase = _controlTimebase;
    }

    if ([AVPictureInPictureController isPictureInPictureSupported]) {
        AVPictureInPictureControllerContentSource *source =
            [[AVPictureInPictureControllerContentSource alloc] initWithSampleBufferDisplayLayer:self.displayLayer
                                                                               playbackDelegate:self];
        self.pipController = [[AVPictureInPictureController alloc] initWithContentSource:source];
        self.pipController.delegate = self;
        self.pipController.canStartPictureInPictureAutomaticallyFromInline = YES;
        if (@available(iOS 15.0, *)) {
            self.pipController.requiresLinearPlayback = YES;
        }
    }
}

- (void)dealloc {
    if (_controlTimebase) {
        CFRelease(_controlTimebase);
        _controlTimebase = NULL;
    }
}

- (void)togglePiP {
    if (self.isActive) {
        [self stopPiP];
    } else {
        [self startPiP];
    }
}

- (void)startPiP {
    [self prepare];
    if (self.pipController && !self.pipController.isPictureInPictureActive) {
        [self.pipController startPictureInPicture];
    }
}

- (void)stopPiP {
    if (self.pipController && self.pipController.isPictureInPictureActive) {
        [self.pipController stopPictureInPicture];
    }
}

- (void)invalidatePlaybackState {
    if (self.pipController) {
        [self.pipController invalidatePlaybackState];
    }
}

- (void)renderConfig:(PRConfig *)config
        segmentIndex:(NSInteger)segIdx
               phase:(PRPhase)phase
       phaseProgress:(double)phaseProgress
    remainingSeconds:(NSTimeInterval)remainingSeconds
           isRunning:(BOOL)isRunning {
    if (!config) return;

    const int width = 512;
    const int height = 512;

    NSDictionary *attrs = @{
        (id)kCVPixelBufferCGImageCompatibilityKey: @YES,
        (id)kCVPixelBufferCGBitmapContextCompatibilityKey: @YES,
        (id)kCVPixelBufferIOSurfacePropertiesKey: @{},
    };
    CVPixelBufferRef pixelBuffer = NULL;
    CVReturn cvRet = CVPixelBufferCreate(kCFAllocatorDefault, width, height,
                                         kCVPixelFormatType_32BGRA,
                                         (__bridge CFDictionaryRef)attrs,
                                         &pixelBuffer);
    if (cvRet != kCVReturnSuccess || !pixelBuffer) return;

    CVPixelBufferLockBaseAddress(pixelBuffer, 0);
    void *base = CVPixelBufferGetBaseAddress(pixelBuffer);
    size_t bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer);
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(base, width, height, 8, bytesPerRow, colorSpace,
                                             kCGBitmapByteOrder32Little | kCGImageAlphaPremultipliedFirst);

    if (ctx) {
        // Flip to UIKit top-left origin so PRRingView renders right-side up
        CGContextTranslateCTM(ctx, 0, height);
        CGContextScaleCTM(ctx, 1.0, -1.0);

        // Dark sleek backing for PiP window
        CGContextSetFillColorWithColor(ctx, [UIColor colorWithRed:0.06 green:0.07 blue:0.09 alpha:1.0].CGColor);
        CGContextFillRect(ctx, CGRectMake(0, 0, width, height));

        // Scale ring neatly to fill the 512x512 PiP square
        PRConfig *pipCfg = [config copy];
        CGFloat scale = 468.0 / MAX(72.0, config.diameter);
        pipCfg.diameter = 468.0;
        pipCfg.ringThickness = MIN(86.0, MAX(12.0, config.ringThickness * scale));

        self.offscreenRing.bounds = CGRectMake(0, 0, 468, 468);
        self.offscreenRing.config = pipCfg;
        self.offscreenRing.activeSegmentIndex = segIdx;
        self.offscreenRing.activePhase = phase;
        self.offscreenRing.phaseProgress = phaseProgress;
        self.offscreenRing.remainingSeconds = remainingSeconds;
        self.offscreenRing.isRunning = isRunning;
        [self.offscreenRing refreshDisplay];
        [self.offscreenRing layoutIfNeeded];

        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, 22, 22);
        [self.offscreenRing.layer renderInContext:ctx];
        CGContextRestoreGState(ctx);

        CGContextRelease(ctx);
    }
    CGColorSpaceRelease(colorSpace);
    CVPixelBufferUnlockBaseAddress(pixelBuffer, 0);

    CMVideoFormatDescriptionRef formatDesc = NULL;
    OSStatus status = CMVideoFormatDescriptionCreateForImageBuffer(kCFAllocatorDefault, pixelBuffer, &formatDesc);
    if (status == noErr && formatDesc) {
        CMSampleTimingInfo timing;
        timing.duration = CMTimeMake(1, 1);
        timing.presentationTimeStamp = self.controlTimebase
            ? CMTimebaseGetTime(self.controlTimebase)
            : CMClockGetTime(CMClockGetHostTimeClock());
        timing.decodeTimeStamp = kCMTimeInvalid;

        CMSampleBufferRef sampleBuffer = NULL;
        status = CMSampleBufferCreateReadyWithImageBuffer(kCFAllocatorDefault, pixelBuffer,
                                                          formatDesc, &timing, &sampleBuffer);
        if (status == noErr && sampleBuffer) {
            CFArrayRef attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, YES);
            if (attachments && CFArrayGetCount(attachments) > 0) {
                CFMutableDictionaryRef dict = (CFMutableDictionaryRef)CFArrayGetValueAtIndex(attachments, 0);
                CFDictionarySetValue(dict, kCMSampleAttachmentKey_DisplayImmediately, kCFBooleanTrue);
            }
            if (self.displayLayer.status == AVQueuedSampleBufferRenderingStatusFailed) {
                [self.displayLayer flush];
            }
            [self.displayLayer enqueueSampleBuffer:sampleBuffer];
            CFRelease(sampleBuffer);
        }
        CFRelease(formatDesc);
    }
    CVPixelBufferRelease(pixelBuffer);
}

#pragma mark - AVPictureInPictureControllerDelegate

- (void)pictureInPictureControllerDidStartPictureInPicture:(AVPictureInPictureController *)pictureInPictureController {
    self.isActive = YES;
    [self invalidatePlaybackState];
    if ([self.delegate respondsToSelector:@selector(pipDidChangeActiveState:)]) {
        [self.delegate pipDidChangeActiveState:YES];
    }
}

- (void)pictureInPictureControllerDidStopPictureInPicture:(AVPictureInPictureController *)pictureInPictureController {
    self.isActive = NO;
    if ([self.delegate respondsToSelector:@selector(pipDidChangeActiveState:)]) {
        [self.delegate pipDidChangeActiveState:NO];
    }
}

#pragma mark - AVPictureInPictureSampleBufferPlaybackDelegate

- (void)pictureInPictureController:(AVPictureInPictureController *)pictureInPictureController
                        setPlaying:(BOOL)playing {
    if ([self.delegate respondsToSelector:@selector(pipDidRequestSetPlaying:)]) {
        [self.delegate pipDidRequestSetPlaying:playing];
    }
    [self invalidatePlaybackState];
}

- (CMTimeRange)pictureInPictureControllerTimeRangeForPlayback:(AVPictureInPictureController *)pictureInPictureController {
    return CMTimeRangeMake(kCMTimeZero, kCMTimePositiveInfinity);
}

- (BOOL)pictureInPictureControllerIsPlaybackPaused:(AVPictureInPictureController *)pictureInPictureController {
    BOOL running = [self.delegate respondsToSelector:@selector(pipIsTimerRunning)]
        ? [self.delegate pipIsTimerRunning] : NO;
    return !running;
}

- (void)pictureInPictureController:(AVPictureInPictureController *)pictureInPictureController
         didTransitionToRenderSize:(CMVideoDimensions)newRenderSize {
    (void)newRenderSize;
}

- (void)pictureInPictureController:(AVPictureInPictureController *)pictureInPictureController
                    skipByInterval:(CMTime)skipInterval
                 completionHandler:(void (^)(void))completionHandler {
    (void)skipInterval;
    if (completionHandler) completionHandler();
}

@end
