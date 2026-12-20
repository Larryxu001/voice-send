static NSWindow *panel;
static NSTextField *liveStatus,*accessSummary,*recent;
static NSStackView *controls;
static NSMutableDictionary *switches;
static NSPopUpButton *delayMenu;
static NSButton *keyButton;
static NSTextField *caption(NSString *s,CGFloat size,BOOL bold){
 NSTextField *label=[NSTextField labelWithString:s];
 label.font=[NSFont systemFontOfSize:size weight:bold?NSFontWeightSemibold:NSFontWeightRegular];
 return label;
}
-(void)refreshSettings{
 if(!panel.visible)return;
 for(NSString *key in switches)[switches[key] setState:[prefs boolForKey:key]];
 [delayMenu selectItemWithTitle:[NSString stringWithFormat:@"%.1f 秒",[prefs doubleForKey:@"delay"]]];
 keyButton.title=recordingKey?@"请按下想用的键…":keyName();
 liveStatus.stringValue=[NSString stringWithFormat:@"● %@",armed?[prefs dictionaryForKey:@"lastAttempt"][@"state"]?:@"正在输入":status?:@"就绪"];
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
 recent.textColor=lines.count?NSColor.labelColor:NSColor.secondaryLabelColor;
}
-(void)changeSwitch:(NSButton*)sender{
 [prefs setBool:sender.state==NSControlStateValueOn forKey:sender.identifier];
 stop(@"已更新设置");[self refreshSettings];
}
-(void)chooseDelay:(NSPopUpButton*)sender{[self delay:sender.selectedItem];[self refreshSettings];}
// Three text sizes only: 20 (window title), 13 (everything), 11 (explanations). 8-point spacing.
static NSTextField *note(NSString *s){
 NSTextField *l=[NSTextField wrappingLabelWithString:s];
 l.font=[NSFont systemFontOfSize:11];l.textColor=NSColor.secondaryLabelColor;
 [l.widthAnchor constraintLessThanOrEqualToConstant:424].active=YES;return l;
}
static NSStackView *vstack(NSArray *views,CGFloat gap){
 NSStackView *v=[NSStackView stackViewWithViews:views];v.orientation=NSUserInterfaceLayoutOrientationVertical;
 v.alignment=NSLayoutAttributeLeading;v.spacing=gap;return v;
}
// Left label, right control, one line.
static NSStackView *line(NSString *label,NSArray *right){
 NSView *spacer=[NSView new];[spacer setContentHuggingPriority:1 forOrientation:NSLayoutConstraintOrientationHorizontal];
 NSMutableArray *v=[NSMutableArray arrayWithObjects:caption(label,13,NO),spacer,nil];[v addObjectsFromArray:right];
 NSStackView *h=[NSStackView stackViewWithViews:v];h.orientation=NSUserInterfaceLayoutOrientationHorizontal;
 h.alignment=NSLayoutAttributeCenterY;h.spacing=8;return h;
}
// A titled group in a rounded card; every card is 472 pt wide.
static void section(NSString *title,NSArray *rows){
 NSTextField *h=caption(title,13,YES);
 NSStackView *inner=vstack(rows,10);inner.translatesAutoresizingMaskIntoConstraints=NO;
 NSBox *card=[NSBox new];card.boxType=NSBoxCustom;card.cornerRadius=10;card.borderWidth=1;
 card.borderColor=NSColor.separatorColor;card.fillColor=NSColor.controlBackgroundColor;card.titlePosition=NSNoTitle;
 card.contentViewMargins=NSZeroSize;
 [card.contentView addSubview:inner];
 [NSLayoutConstraint activateConstraints:@[
  [inner.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor constant:16],
  [inner.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor constant:-16],
  [inner.topAnchor constraintEqualToAnchor:card.contentView.topAnchor constant:12],
  [inner.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor constant:-12],
  [card.widthAnchor constraintEqualToConstant:472]]];
 for(NSView *r in rows)if([r isKindOfClass:NSStackView.class]&&((NSStackView*)r).orientation==NSUserInterfaceLayoutOrientationHorizontal)
  [r.widthAnchor constraintEqualToAnchor:inner.widthAnchor].active=YES;
 NSStackView *g=vstack(@[h,card],6);[controls addArrangedSubview:g];
}
-(void)showSettings:(id)sender{
 if(!panel){
  panel=[[NSWindow alloc]initWithContentRect:NSMakeRect(0,0,520,600) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable backing:NSBackingStoreBuffered defer:NO];
  panel.title=@"Voice Send";panel.releasedWhenClosed=NO;[panel center];
  controls=vstack(@[],20);controls.translatesAutoresizingMaskIntoConstraints=NO;
  [panel.contentView addSubview:controls];
  [NSLayoutConstraint activateConstraints:@[
   [controls.leadingAnchor constraintEqualToAnchor:panel.contentView.leadingAnchor constant:24],
   [controls.topAnchor constraintEqualToAnchor:panel.contentView.topAnchor constant:24],
   [panel.contentView.trailingAnchor constraintEqualToAnchor:controls.trailingAnchor constant:24],
   [panel.contentView.bottomAnchor constraintEqualToAnchor:controls.bottomAnchor constant:24]]];
  switches=[NSMutableDictionary dictionary];
  // Header: name and live status
  liveStatus=caption(@"就绪",13,NO);liveStatus.textColor=NSColor.secondaryLabelColor;
  [controls addArrangedSubview:vstack(@[caption(@"Voice Send",20,YES),liveStatus],2)];
  // General
  NSSwitch *master=[NSSwitch new];master.target=self;master.action=@selector(changeSwitch:);
  master.identifier=@"enabled";switches[@"enabled"]=master;
  keyButton=[NSButton buttonWithTitle:keyName() target:self action:@selector(recordKey:)];
  NSButton *resetButton=[NSButton buttonWithTitle:@"恢复默认" target:self action:@selector(resetKey:)];
  delayMenu=[[NSPopUpButton alloc]initWithFrame:NSZeroRect pullsDown:NO];
  for(NSNumber *n in @[@0.5,@0.8,@1.2,@2.0]){
   [delayMenu addItemWithTitle:[NSString stringWithFormat:@"%.1f 秒",n.doubleValue]];delayMenu.lastItem.representedObject=n;
  }
  delayMenu.target=self;delayMenu.action=@selector(chooseDelay:);
  section(@"通用",@[
   line(@"启用自动发送",@[master]),
   line(@"按住说话的快捷键",@[keyButton,resetButton]),
   note(@"点按钮后按键盘上的任意单个键即可，不支持组合键。必须与输入法里设置的听写键相同。"),
   line(@"文字稳定后等待",@[delayMenu])]);
  // Apps
  NSMutableDictionary *apps=builtins.mutableCopy;[apps addEntriesFromDictionary:[prefs dictionaryForKey:@"added"]?:@{}];
  NSStackView *grid=vstack(@[],8);NSStackView *row=nil;int col=0;
  for(NSString *key in [apps keysSortedByValueUsingSelector:@selector(localizedStandardCompare:)]){
   if(col++%3==0){row=[NSStackView stackViewWithViews:@[]];row.spacing=8;[grid addArrangedSubview:row];}
   NSButton *b=[NSButton checkboxWithTitle:apps[key] target:self action:@selector(changeSwitch:)];
   b.identifier=[@"allow." stringByAppendingString:key];switches[b.identifier]=b;
   [b.widthAnchor constraintEqualToConstant:136].active=YES;[row addArrangedSubview:b];
  }
  section(@"自动发送的应用",@[grid,note(@"取消勾选后仍可语音输入，只是不自动发送。浏览器仅限指定 AI 网站。"),
   [NSButton buttonWithTitle:@"添加应用…" target:self action:@selector(add:)]]);
  // Permissions
  accessSummary=caption(@"检查中",13,NO);
  NSStackView *btns=[NSStackView stackViewWithViews:@[
   [NSButton buttonWithTitle:@"辅助功能" target:self action:@selector(permissions:)],
   [NSButton buttonWithTitle:@"输入监控" target:self action:@selector(inputAccess:)],
   [NSButton buttonWithTitle:@"微信录屏" target:self action:@selector(screen:)],
   [NSButton buttonWithTitle:@"检查应用" target:self action:@selector(diagnose:)]]];btns.spacing=8;
  section(@"权限与诊断",@[accessSummary,btns]);
  // Recent
  recent=caption(@"",13,NO);recent.maximumNumberOfLines=4;
  section(@"最近操作",@[recent]);
 }
 [panel.contentView layoutSubtreeIfNeeded];
 [panel setContentSize:controls.fittingSize.width?NSMakeSize(520,controls.fittingSize.height+48):NSMakeSize(520,600)];
 [panel makeKeyAndOrderFront:nil];[NSApp activateIgnoringOtherApps:YES];[self refreshSettings];
}
-(void)inputAccess:(id)sender{[NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"]];}
