#import <TargetConditionals.h>
#import <CoreGraphics/CoreGraphics.h>
#import <dlfcn.h>
#import <objc/message.h>
#import <objc/runtime.h>

void FiveMinLoadAppKit(void) {
#if TARGET_OS_MACCATALYST
    dlopen("/System/Library/Frameworks/AppKit.framework/AppKit", RTLD_NOW);
#endif
}

void *FiveMinMakeStatusItem(void) {
#if TARGET_OS_MACCATALYST
    FiveMinLoadAppKit();
    Class cls = objc_getClass("NSStatusBar");
    if (cls == Nil) {
        return NULL;
    }
    id bar = ((id (*)(id, SEL))objc_msgSend)((id)cls, sel_registerName("systemStatusBar"));
    if (bar == nil) {
        return NULL;
    }
    return ((id (*)(id, SEL, CGFloat))objc_msgSend)(bar, sel_registerName("statusItemWithLength:"), (CGFloat)-1.0);
#else
    return NULL;
#endif
}
