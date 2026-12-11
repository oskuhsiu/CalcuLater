#import "TeachingBoardDrawing.h"
#import "ChildUIKit.h"
#import <math.h>

UIFont *TeachingBoardFont(UIView *view, UIFontTextStyle style, CGFloat size, UIFontWeight weight, CGFloat limit) {
    return [[UIFontMetrics metricsForTextStyle:style] scaledFontForFont:[ChildUI roundedFontOfSize:size weight:weight]
        maximumPointSize:limit compatibleWithTraitCollection:view.traitCollection];
}

CGFloat TeachingBoardTextHeight(NSString *text, UIFont *font, CGFloat width, BOOL padded) {
    if (!text.length || (!padded && width <= 0)) return 0;
    CGSize size = CGSizeMake(padded ? MAX(1, width) : width, CGFLOAT_MAX);
    CGFloat textHeight = [text boundingRectWithSize:size options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading
        attributes:@{NSFontAttributeName:font} context:nil].size.height;
    return padded ? ceil(MAX(font.lineHeight, textHeight)) + 2 : ceil(textHeight);
}

CGFloat TeachingBoardMaximumTextHeight(NSArray<NSString *> *texts, UIFont *font, CGFloat width, BOOL padded) {
    CGFloat height = 0;
    for (NSString *text in texts) height = MAX(height, TeachingBoardTextHeight(text, font, width, padded));
    return height;
}

UILabel *TeachingBoardLabel(UIView *parent, CGRect frame, NSString *identifier, UIFont *font,
                            NSString *text, TeachingBoardLabelStyle style) {
    UILabel *label = [[UILabel alloc] initWithFrame:frame];
    BOOL singleLine = style == TeachingBoardLabelCenteredSingleLine;
    label.numberOfLines = singleLine ? 1 : 0;
    if (style == TeachingBoardLabelWrapping) label.lineBreakMode = NSLineBreakByWordWrapping;
    if (style == TeachingBoardLabelCentered || singleLine) {
        label.textAlignment = NSTextAlignmentCenter;
        label.adjustsFontSizeToFitWidth = singleLine;
        label.minimumScaleFactor = 0.85;
    }
    label.font = font;
    label.textColor = ChildUI.brownText;
    label.text = text;
    label.isAccessibilityElement = NO;
    label.accessibilityIdentifier = identifier;
    [parent addSubview:label];
    return label;
}
