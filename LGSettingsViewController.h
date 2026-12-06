// LiquidWA — panel de ajustes dentro de WhatsApp
// Por AZA

#import <UIKit/UIKit.h>

@interface LGSettingsViewController : UIViewController <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong, readonly) UITableView *tableView;
+ (void)presentFromTopViewController;
@end
