#import <UIKit/UIKit.h>

static inline BOOL SILStringContains(NSString *haystack, NSString *needle) {
    if (!haystack || !needle || needle.length == 0) return NO;
    return [haystack rangeOfString:needle].location != NSNotFound;
}

static inline BOOL SILStringContainsCI(NSString *haystack, NSString *needle) {
    if (!haystack || !needle || needle.length == 0) return NO;
    return [haystack rangeOfString:needle options:NSCaseInsensitiveSearch].location != NSNotFound;
}

@interface SILCompatAlert : NSObject

+ (void)showAlertWithTitle:(NSString *)title
                   message:(NSString *)message
               cancelTitle:(NSString *)cancelTitle;

+ (void)showTextPromptWithTitle:(NSString *)title
                        message:(NSString *)message
                    placeholder:(NSString *)placeholder
                    initialText:(NSString *)initialText
                    confirmTitle:(NSString *)confirmTitle
                    completion:(void (^)(NSString *text))completion;

+ (void)showActionSheetWithTitle:(NSString *)title
                        fromView:(UIView *)sourceView
                    buttonTitles:(NSArray<NSString *> *)titles
                      completion:(void (^)(NSInteger index))completion;

@end
