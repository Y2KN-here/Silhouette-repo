#import "SILCompat.h"
#import <objc/runtime.h>

@interface SILAlertRunner : NSObject <UIAlertViewDelegate, UIActionSheetDelegate>
@property (copy, nonatomic) void (^alertTextCompletion)(NSString *text);
@property (copy, nonatomic) void (^sheetCompletion)(NSInteger index);
@end

static const void *kSILRunnerAssocKey = &kSILRunnerAssocKey;

@implementation SILAlertRunner

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (self.alertTextCompletion) {
        if (buttonIndex != alertView.cancelButtonIndex) {
            UITextField *tf = [alertView textFieldAtIndex:0];
            self.alertTextCompletion(tf.text ?: @"");
        }
    }
    objc_setAssociatedObject(alertView, kSILRunnerAssocKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (self.sheetCompletion && buttonIndex != actionSheet.cancelButtonIndex && buttonIndex >= 0) {
        self.sheetCompletion(buttonIndex);
    }
    objc_setAssociatedObject(actionSheet, kSILRunnerAssocKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

@end

@implementation SILCompatAlert

+ (void)showAlertWithTitle:(NSString *)title
                   message:(NSString *)message
               cancelTitle:(NSString *)cancelTitle {
    UIAlertView *av = [[UIAlertView alloc] initWithTitle:title
                                                 message:message
                                                delegate:nil
                                       cancelButtonTitle:(cancelTitle ?: @"OK")
                                       otherButtonTitles:nil];
    [av show];
}

+ (void)showTextPromptWithTitle:(NSString *)title
                        message:(NSString *)message
                    placeholder:(NSString *)placeholder
                    initialText:(NSString *)initialText
                   confirmTitle:(NSString *)confirmTitle
                     completion:(void (^)(NSString *text))completion {
    SILAlertRunner *runner = [[SILAlertRunner alloc] init];
    runner.alertTextCompletion = completion;

    UIAlertView *av = [[UIAlertView alloc] initWithTitle:title
                                                 message:message
                                                delegate:runner
                                       cancelButtonTitle:@"Cancel"
                                       otherButtonTitles:(confirmTitle ?: @"OK"), nil];
    av.alertViewStyle = UIAlertViewStylePlainTextInput;
    UITextField *tf = [av textFieldAtIndex:0];
    tf.placeholder = placeholder;
    tf.text = initialText;
    objc_setAssociatedObject(av, kSILRunnerAssocKey, runner, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [av show];
}

+ (void)showActionSheetWithTitle:(NSString *)title
                        fromView:(UIView *)sourceView
                    buttonTitles:(NSArray<NSString *> *)titles
                      completion:(void (^)(NSInteger index))completion {
    SILAlertRunner *runner = [[SILAlertRunner alloc] init];
    runner.sheetCompletion = completion;

    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:title
                                                       delegate:runner
                                              cancelButtonTitle:nil
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:nil];
    for (NSString *t in titles) {
        [sheet addButtonWithTitle:t];
    }
    sheet.cancelButtonIndex = [sheet addButtonWithTitle:@"Cancel"];
    objc_setAssociatedObject(sheet, kSILRunnerAssocKey, runner, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    if (sourceView && sourceView.window) {
        if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
            [sheet showFromRect:sourceView.bounds inView:sourceView animated:YES];
        } else {
            [sheet showInView:sourceView.window];
        }
    } else {
        UIWindow *win = [UIApplication sharedApplication].keyWindow;
        [sheet showInView:win];
    }
}

@end
