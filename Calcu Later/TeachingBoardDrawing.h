#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSUInteger, TeachingBoardLabelStyle) {
    TeachingBoardLabelNatural,
    TeachingBoardLabelWrapping,
    TeachingBoardLabelCentered,
    TeachingBoardLabelCenteredSingleLine,
};

UIFont *TeachingBoardFont(UIView *view, UIFontTextStyle style, CGFloat size, UIFontWeight weight, CGFloat limit);
CGFloat TeachingBoardTextHeight(NSString *text, UIFont *font, CGFloat width, BOOL padded);
CGFloat TeachingBoardMaximumTextHeight(NSArray<NSString *> *texts, UIFont *font, CGFloat width, BOOL padded);
UILabel *TeachingBoardLabel(UIView *parent, CGRect frame, NSString *identifier, UIFont *font,
                            NSString * _Nullable text, TeachingBoardLabelStyle style);

static inline void TeachingAddLine(CGContextRef context, CGFloat x1, CGFloat y1, CGFloat x2, CGFloat y2) {
    CGContextMoveToPoint(context, x1, y1);
    CGContextAddLineToPoint(context, x2, y2);
}

NS_ASSUME_NONNULL_END
