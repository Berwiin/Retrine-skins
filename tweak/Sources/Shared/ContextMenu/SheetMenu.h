#import <UIKit/UIKit.h>

void SGSheetMenuUpdate(UITableView *table, NSString *layoutKey);
// NO when installing or removing our own row order.
BOOL SGSheetMenuWillReload(UITableView *table);
void SGSheetMenuDidDisappear(UITableView *table);
BOOL SGSheetMenuRead(UITableView *table);
