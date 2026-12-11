#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

UIStackView *ChildStack(NSArray<UIView *> *views, UILayoutConstraintAxis axis, CGFloat spacing);
UIScrollView *ChildScroll(UIView *content, NSString * _Nullable identifier, NSDirectionalEdgeInsets insets, CGFloat maximumWidth);
void ChildMountView(UIView *view, UIView *host, NSLayoutYAxisAnchor *top, UILayoutGuide * _Nullable edges, NSDirectionalEdgeInsets insets);
NSLayoutConstraint *ChildConstraintWithPriority(NSLayoutConstraint *constraint, UILayoutPriority priority);

/// 共用兒童風格設計系統（§1 視覺語言）。
/// 顏色、字體、軟陰影、按鈕等元件的單一來源。
@interface ChildUI : NSObject

#pragma mark - Colors (§1.1)

@property (class, nonatomic, readonly) UIColor *creamBackground;   // #FFF9F0
@property (class, nonatomic, readonly) UIColor *brownText;         // 深棕，數字主色
@property (class, nonatomic, readonly) UIColor *calmGreen;         // 沉穩綠，答案

@property (class, nonatomic, readonly) UIColor *pinkAccent;        // 粉紅 #FF8FA3
@property (class, nonatomic, readonly) UIColor *pumpkinOrange;     // 南瓜橘
@property (class, nonatomic, readonly) UIColor *eggYolk;           // 蛋黃
@property (class, nonatomic, readonly) UIColor *mintGreen;         // 薄荷綠
@property (class, nonatomic, readonly) UIColor *skyBlue;           // 天藍
@property (class, nonatomic, readonly) UIColor *lavender;          // 薰衣草紫

/// 6 色循環，mod size 安全處理（負數也支援）。
+ (UIColor *)candyColorAtIndex:(NSInteger)index;

#pragma mark - Fonts (§1.1)

/// SF Rounded monospaced digit font。
+ (UIFont *)roundedMonoFontOfSize:(CGFloat)size weight:(UIFontWeight)weight;

/// SF Rounded proportional。一般文字用。既有固定排版不會自動放大。
+ (UIFont *)roundedFontOfSize:(CGFloat)size weight:(UIFontWeight)weight;

/// Opt-in Dynamic Type helpers. Choose a cap that the receiving layout can fit.
/// Set adjustsFontForContentSizeCategory on the receiving label as appropriate.
+ (UIFont *)scaledRoundedFontOfSize:(CGFloat)size
                            weight:(UIFontWeight)weight
                         textStyle:(UIFontTextStyle)textStyle
                  maximumPointSize:(CGFloat)maximumPointSize;
+ (UIFont *)scaledRoundedMonoFontOfSize:(CGFloat)size
                                weight:(UIFontWeight)weight
                             textStyle:(UIFontTextStyle)textStyle
                      maximumPointSize:(CGFloat)maximumPointSize;

/// Central motion preference; evaluate when starting an animation, not once at launch.
@property (class, nonatomic, readonly) BOOL motionEnabled;

#pragma mark - Common modifiers

/// 把軟陰影掛上去：offset (0, 4)、blur 12、opacity 0.10。
+ (void)applySoftShadowOnLayer:(CALayer *)layer;

/// 答對綠 / 答錯粉（柔色）.
@property (class, nonatomic, readonly) UIColor *correctGreen;
@property (class, nonatomic, readonly) UIColor *wrongPink;

+ (UIStackView *)scrollingColumnInView:(UIView *)view below:(NSLayoutYAxisAnchor *)topAnchor;
+ (void)installContent:(UIView *)content
          inScrollView:(UIScrollView *)scroll
                insets:(NSDirectionalEdgeInsets)insets
          maximumWidth:(CGFloat)maximumWidth;

@end

/// Multiline text inside a width-constrained scrolling stack. Refreshes its
/// fitting width after layout, so long stories wrap instead of clipping.
@interface ChildWrappingLabel : UILabel
+ (instancetype)labelWithFont:(UIFont *)font text:(nullable NSString *)text;
@end

UIImageView *ChildMountNavigationCard(UIView *card, UILabel *title, UILabel *detail, UILabel * _Nullable footer);
void ChildSetNavigationCardSymbol(UIImageView *icon, NSString *symbol, UIColor *accent);


#pragma mark - ChildButton

/// 兒童風格按鈕：大圓角、糖果色背景、SF Rounded 字、按下縮放動畫。
@interface ChildButton : UIButton
+ (instancetype)buttonWithTitle:(NSString *)title backgroundColor:(UIColor *)bg;
+ (instancetype)buttonWithTitle:(NSString *)title backgroundColor:(UIColor *)color
                      identifier:(nullable NSString *)identifier target:(id)target action:(SEL _Nullable)action;
+ (instancetype)navigationCardWithTitle:(NSString *)title detail:(NSString *)detail
                                symbol:(NSString *)symbol accent:(UIColor *)accent
                            identifier:(NSString *)identifier target:(id)target action:(SEL)action;
@end

NS_ASSUME_NONNULL_END
