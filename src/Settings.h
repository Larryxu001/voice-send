static NSWindow *panel;
static NSTextField *liveStatus,*accessSummary,*recent;
static NSStackView *controls;
static NSMutableDictionary *switches;
static NSPopUpButton *delayMenu;
static NSTextField *caption(NSString *s,CGFloat size,BOOL bold){
 NSTextField *label=[NSTextField labelWithString:s];
 label.font=[NSFont systemFontOfSize:size weight:bold?NSFontWeightSemibold:NSFontWeightRegular];
 return label;
}
-(void)refreshSettings{
 if(!panel.visible)return;
 for(NSString *key in switches)[switches[key] setState:[prefs boolForKey:key]];
 [delayMenu selectItemWithTitle:[NSString stringWithFormat:@"%.1f 秒",[prefs doubleForKey:@"delay"]]];
 liveStatus.stringValue=armed?[prefs dictionaryForKey:@"lastAttempt"][@"state"]?:@"正在输入":status?:@"就绪";
 accessSummary.stringValue=[NSString stringWithFormat:@"辅助功能 %@     按键监听 %@     微信录屏 %@",
 AXIsProcessTrusted()?@"✓":@"未授权",controlTap&&CGEventTapIsEnabled(controlTap)?@"✓":@"未启用",CGPreflightScreenCaptureAccess()?@"✓":@"未授权"];
 NSMutableArray *lines=[NSMutableArray array];
 NSDateFormatter *fmt=[NSDateFormatter new];fmt.dateFormat=@"HH:mm:ss";
 for(NSDictionary *r in [prefs arrayForKey:@"history"]){
  NSString *key=r[@"app"];
  [lines addObject:[NSString stringWithFormat:@"%@   %@   %@",[fmt stringFromDate:r[@"time"]],builtins[key]?:[prefs dictionaryForKey:@"added"][key]?:key,r[@"result"]]];
  if(lines.count==4)break;
 }
 recent.stringValue=lines.count?[lines componentsJoinedByString:@"\n"]:@"还没有操作记录";
}
-(void)changeSwitch:(NSButton*)sender{
 [prefs setBool:sender.state==NSControlStateValueOn forKey:sender.identifier];
 stop(@"已更新设置");[self refreshSettings];
}
-(void)chooseDelay:(NSPopUpButton*)sender{[self delay:sender.selectedItem];[self refreshSettings];}
-(void)showSettings:(id)sender{
 if(!panel){
  panel=[[NSWindow alloc]initWithContentRect:NSMakeRect(0,0,548,620) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable backing:NSBackingStoreBuffered defer:NO];
  panel.title=@"Voice Send · 设置";panel.releasedWhenClosed=NO;[panel center];
  controls=[NSStackView stackViewWithViews:@[]];controls.orientation=NSUserInterfaceLayoutOrientationVertical;
  controls.alignment=NSLayoutAttributeLeading;controls.spacing=13;controls.translatesAutoresizingMaskIntoConstraints=NO;
  [panel.contentView addSubview:controls];
  [controls.leadingAnchor constraintEqualToAnchor:panel.contentView.leadingAnchor constant:26].active=YES;
  [controls.topAnchor constraintEqualToAnchor:panel.contentView.topAnchor constant:22].active=YES;
  [NSTimer scheduledTimerWithTimeInterval:.6 repeats:YES block:^(NSTimer*t){[self refreshSettings];}];
 }
 for(NSView *v in controls.arrangedSubviews.copy)[v removeFromSuperview];
 switches=[NSMutableDictionary dictionary];
 [controls addArrangedSubview:caption(@"Voice Send",23,YES)];
 liveStatus=caption(@"就绪",14,NO);liveStatus.textColor=NSColor.controlAccentColor;
 [controls addArrangedSubview:liveStatus];
 NSButton *master=[NSButton checkboxWithTitle:@"启用自动发送" target:self action:@selector(changeSwitch:)];
 master.identifier=@"enabled";switches[@"enabled"]=master;
 delayMenu=[[NSPopUpButton alloc]initWithFrame:NSZeroRect pullsDown:NO];
 for(NSNumber *n in @[@0.5,@0.8,@1.2,@2.0]){
  [delayMenu addItemWithTitle:[NSString stringWithFormat:@"%.1f 秒",n.doubleValue]];delayMenu.lastItem.representedObject=n;
 }
 delayMenu.target=self;delayMenu.action=@selector(chooseDelay:);
 [controls addArrangedSubview:[NSStackView stackViewWithViews:@[master,caption(@"      文字稳定后等待",13,NO),delayMenu]]];
 [controls addArrangedSubview:caption(@"自动发送应用",14,YES)];
 [controls addArrangedSubview:caption(@"取消勾选后仍可语音输入。浏览器仅限指定 AI 网站。",12,NO)];
 NSMutableDictionary *apps=builtins.mutableCopy;[apps addEntriesFromDictionary:[prefs dictionaryForKey:@"added"]?:@{}];
 NSStackView *list=[NSStackView stackViewWithViews:@[]];list.orientation=NSUserInterfaceLayoutOrientationVertical;list.alignment=NSLayoutAttributeLeading;
 NSStackView *row=nil;int col=0;
 for(NSString *key in [apps keysSortedByValueUsingSelector:@selector(localizedStandardCompare:)]){
  if(col++%3==0){row=[NSStackView stackViewWithViews:@[]];[list addArrangedSubview:row];}
  NSButton *b=[NSButton checkboxWithTitle:apps[key] target:self action:@selector(changeSwitch:)];
  b.identifier=[@"allow." stringByAppendingString:key];switches[b.identifier]=b;
  [b.widthAnchor constraintEqualToConstant:150].active=YES;[row addArrangedSubview:b];
 }
 [list layoutSubtreeIfNeeded];list.frame=NSMakeRect(0,0,480,list.fittingSize.height);
 NSScrollView *scroll=[NSScrollView new];scroll.documentView=list;scroll.hasVerticalScroller=YES;scroll.drawsBackground=NO;
 [scroll.widthAnchor constraintEqualToConstant:494].active=YES;[scroll.heightAnchor constraintEqualToConstant:145].active=YES;
 [controls addArrangedSubview:scroll];
 [controls addArrangedSubview:caption(@"权限与诊断",14,YES)];
 accessSummary=caption(@"检查中",13,NO);[controls addArrangedSubview:accessSummary];
 [controls addArrangedSubview:[NSStackView stackViewWithViews:@[
 [NSButton buttonWithTitle:@"辅助功能" target:self action:@selector(permissions:)],
 [NSButton buttonWithTitle:@"输入监控" target:self action:@selector(inputAccess:)],
 [NSButton buttonWithTitle:@"微信录屏" target:self action:@selector(screen:)],
 [NSButton buttonWithTitle:@"检查应用" target:self action:@selector(diagnose:)],
 [NSButton buttonWithTitle:@"添加应用" target:self action:@selector(add:)]]]];
 [controls addArrangedSubview:caption(@"最近操作",14,YES)];
 recent=[NSTextField wrappingLabelWithString:@""];[recent.widthAnchor constraintEqualToConstant:490].active=YES;
 [controls addArrangedSubview:recent];
 [panel makeKeyAndOrderFront:nil];[NSApp activateIgnoringOtherApps:YES];[self refreshSettings];
}
-(void)inputAccess:(id)sender{[NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"]];}
