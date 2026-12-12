#include "paths.h"
#import <Foundation/Foundation.h>
#import <TargetConditionals.h>

#if TARGET_OS_IPHONE
#import <UIKit/UIKit.h>
#else
#import <AppKit/AppKit.h>
#endif

void PATHS::OpenUrl(const std::string& url)
{
    NSURL *target = [NSURL URLWithString:[NSString stringWithUTF8String:url.c_str()]];
    if (!target) return;
#if TARGET_OS_IPHONE
    dispatch_async(dispatch_get_main_queue(), ^{
        [[UIApplication sharedApplication] openURL:target options:@{} completionHandler:nil];
    });
#else
    [[NSWorkspace sharedWorkspace] openURL:target];
#endif
}

void PATHS::OpenBin(const std::string&, const std::string&)
{
#if !TARGET_OS_IPHONE
    NSURL *directory = NSBundle.mainBundle.bundleURL.URLByDeletingLastPathComponent;
    NSURL *editor = [directory URLByAppendingPathComponent:@"SR-Editor3.app"];
    [[NSWorkspace sharedWorkspace] openApplicationAtURL:editor
        configuration:[NSWorkspaceOpenConfiguration configuration] completionHandler:nil];
#endif
}
