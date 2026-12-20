#import <IOKit/hidsystem/IOLLEvent.h>
#import <Cocoa/Cocoa.h>
#import <CoreAudio/CoreAudio.h>
#import <Carbon/Carbon.h>
id get(id x,NSString *k){if(!x)return nil;
#ifdef TESTING
 if([x isKindOfClass:NSDictionary.class])return x[k];
#endif
 CFTypeRef v=NULL;AXUIElementCopyAttributeValue((__bridge AXUIElementRef)x,(__bridge CFStringRef)k,&v);return CFBridgingRelease(v);}
int mic(void){
 AudioObjectPropertyAddress a={kAudioHardwarePropertyProcessObjectList,kAudioObjectPropertyScopeGlobal,0};
 AudioObjectID ids[512]; UInt32 n=sizeof(ids);
 if(AudioObjectGetPropertyData(1,&a,0,NULL,&n,ids))return -1;
 for(int i=0;i<n/sizeof(*ids);i++){
  UInt32 active=0,s=4; a.mSelector=kAudioProcessPropertyIsRunningInput;
  if(AudioObjectGetPropertyData(ids[i],&a,0,NULL,&s,&active)||!active)continue;
  pid_t pid=0;a.mSelector=kAudioProcessPropertyPID;
  if(!AudioObjectGetPropertyData(ids[i],&a,0,NULL,&s,&pid)&&[[NSRunningApplication runningApplicationWithProcessIdentifier:pid].bundleIdentifier isEqual:@"com.tencent.inputmethod.wetype"])return YES;
 }
 return NO;
}
static NSString *const Gemini=@"com.google.GeminiMacOS";
static NSString *const GPT=@"com.openai.codex", *const Claude=@"com.anthropic.claudefordesktop", *const WX=@"com.tencent.xinWeChat", *const Lark=@"com.electron.lark", *const DS=@"com.deepseek.dsh";
static NSStatusItem *item;
static NSUserDefaults *prefs;
static NSDictionary *builtins;
static id app,win,box;
static NSString *bid,*last,*windowTitle,*status,*baseline;
static BOOL wasDown,armed,heard;
static NSString *keySymbol(void);
static double lastOtherKey;
static int dbgRetext;
static double start,up,lastChange;
static int pid;
id parent(id e,int n){while(n-- && e)e=get(e,@"AXParent");return e;}
BOOL cls(id e,NSString *name){return [get(e,@"AXDOMClassList") containsObject:name];}
id unique(id,NSString *,BOOL,int);
#include "Browser.h"
// DeepSeek Harness uses hashed CSS-module class names (e.g. "JZLxKW_input"); the prefix changes
// between builds, so only the readable suffix is matched.
static BOOL clsSuffix(id e,NSString *suffix){
 for(id c in get(e,@"AXDOMClassList"))if([c isKindOfClass:NSString.class]&&[c hasSuffix:suffix])return YES;
 return NO;
}
BOOL editor(id e,NSString *bundle){
 if(![get(e,@"AXRole") isEqual:@"AXTextArea"])return NO;
 if(browser(bundle))return webEditor(e);
 NSString *d=get(e,@"AXDescription");
 if([bundle isEqual:Gemini])return [d containsString:@"Gemini"]&&([get(parent(e,1),@"AXRole") isEqual:@"AXScrollArea"]||[get(parent(e,2),@"AXRole") isEqual:@"AXScrollArea"]);
 if([bundle isEqual:GPT])return cls(e,@"ProseMirror")&&([d containsString:@"ChatGPT"]||[d containsString:@"Codex"]||[d isEqual:@"Prompt"]);
 if([bundle isEqual:Claude])return cls(e,@"ProseMirror")&&([d isEqual:@"Prompt"]||cls(parent(e,2),@"cds-composer-metrics"));
 if([bundle isEqual:DS])return clsSuffix(e,@"_input")&&clsSuffix(parent(e,2),@"_card");
 if([bundle isEqual:Lark])return cls(e,@"editor-kit-container")&&([get(e,@"AXFocused")boolValue]||cls(parent(e,2),@"lark__editor--chat"));
 
 return [get(e,@"AXFocused") boolValue];
}
BOOL matchesButton(id b,NSString *bundle){
 if(![get(b,@"AXRole") isEqual:@"AXButton"]||![get(b,@"AXEnabled") boolValue])return NO;
 if([bundle isEqual:Gemini])return [get(b,@"AXIdentifier") isEqual:@"send_button"]&&[@[@"提交",@"发送",@"Send",@"Submit"] containsObject:get(b,@"AXDescription")];
 if([bundle isEqual:Lark])return cls(b,@"send-button-container")&&!cls(b,@"send-button-container--disable");
 if(browser(bundle)&&([get(b,@"AXDOMIdentifier")isEqual:@"send-button"]||[get(b,@"AXDescription")isEqual:@"提交"]))return YES;
 NSArray *names=@[@"发送",@"发送消息",@"发送提示",@"Send",@"Send message",@"Send Message",@"Send prompt",@"Send now"];
 for(NSString *key in @[@"AXTitle",@"AXDescription",@"AXHelp"]){
  NSString *label=get(b,key);
  if([bundle isEqual:GPT]&&[@[@"引导",@"Steer",@"排队",@"Queue"] containsObject:label])return YES;
  if([names containsObject:label]||[label hasPrefix:@"Send message ("]||[label hasPrefix:@"发送 ("]||[label hasPrefix:@"发送（"])return YES;
 }
 return NO;
}
void collect(id e,NSString *bundle,BOOL buttons,int depth,int *budget,NSMutableArray *hits){
 if(!e||depth<0||hits.count>1||--*budget<0)return;
 if(buttons?matchesButton(e,bundle):editor(e,bundle)){[hits addObject:e];return;}
 if(buttons&&[get(e,@"AXRole") isEqual:@"AXTextArea"])return;
 for(id c in get(e,@"AXChildren")){
  collect(c,bundle,buttons,depth-1,budget,hits);
  if(*budget<0||hits.count>1)return;
 }
}
id unique(id root,NSString *bundle,BOOL buttons,int depth){
 int budget=buttons?180:4800;
 NSMutableArray *hits=[NSMutableArray array];
 collect(root,bundle,buttons,depth,&budget,hits);
 return budget>=0&&hits.count==1?hits.firstObject:nil;
}
static int composerLevels(NSString *bundle){return [bundle isEqual:Claude]?6:[bundle isEqual:Lark]?2:[bundle isEqual:GPT]?1:2;
}
id sendButton(id e,NSString *bundle){
 if(browser(bundle))return unique(webRoot(e,YES),bundle,YES,6);
 id root=parent(e,composerLevels(bundle));
 if(!root||[get(root,@"AXRole") isEqual:@"AXWindow"])return nil;
 return unique(root,bundle,YES,[bundle isEqual:Claude]?6:3);
}
BOOL larkPrompt(id e,NSString *s){
 if(!cls(e,@"editor-kit-container"))return NO;
 NSString *clean=[s stringByReplacingOccurrencesOfString:@"\u200b" withString:@""];
 clean=[clean stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
 BOOL prompt=[clean hasPrefix:@"发送给 "]||[clean hasPrefix:@"Message "];
 if(!prompt)for(NSString *line in [clean componentsSeparatedByString:@"\n"])
  if([line hasPrefix:@"发送给 "]||[line hasPrefix:@"Message "]){prompt=YES;break;}
 if(!prompt)return NO;
 for(id b in get(parent(e,2),@"AXChildren"))
  if(cls(b,@"send-button-container")&&cls(b,@"send-button-container--disable"))return YES;
 return NO;
}
NSString *value(id e){
 id s=get(e,@"AXValue");
 if(![s isKindOfClass:NSString.class])return nil;
 s=[s stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@" \t\r\n\u200b\u00a0\u3000\ufeff"]];
 return larkPrompt(e,s)?@"":s;
}
BOOL allowed(NSString *bundle){
 return [prefs boolForKey:@"enabled"]&&bundle&&[prefs boolForKey:[@"allow." stringByAppendingString:bundle]]&&(builtins[bundle]||[prefs dictionaryForKey:@"added"][bundle]);
}
void stage(NSString *reason){
 NSDictionary *entry=@{@"state":reason,@"time":[NSDate date]};
 [prefs setObject:entry forKey:@"lastAttempt"];
 if(bid)[prefs setObject:entry forKey:[@"last." stringByAppendingString:bid]];
}
// Diagnostics: one line per attempt in ~/Library/Logs/VoiceSend/diagnostics.log.
// Records timings and yes/no facts only, never any text from the chat box.
double now(void);
static int diagFocusLost=0;
static int dbgButton=-1,dbgLen=-1,dbgMic=-1;
static void diagLog(NSString *reason){
#ifndef SIMULATION
 double t=now();
 NSString *dir=[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Logs/VoiceSend"];
 [NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
 NSString *path=[dir stringByAppendingPathComponent:@"diagnostics.log"];
 NSDateFormatter *f=[NSDateFormatter new];f.dateFormat=@"yyyy-MM-dd HH:mm:ss";
 NSString *row=[NSString stringWithFormat:@"%@ | %@ | 结果=%@ | 按住=%.2fs | 听到收音=%d | 松手后=%.2fs | 文字长度=%d | 找到发送按钮=%d | 收音状态=%d | 焦点丢失=%d | 文字重变=%d\n",
  [f stringFromDate:[NSDate date]],bid?:@"?",reason,start?t-start:0,heard,up?t-up:-1.0,dbgLen,dbgButton,dbgMic,diagFocusLost,dbgRetext];
 NSFileHandle *h=[NSFileHandle fileHandleForWritingAtPath:path];
 if(!h){[NSFileManager.defaultManager createFileAtPath:path contents:nil attributes:nil];h=[NSFileHandle fileHandleForWritingAtPath:path];}
 [h seekToEndOfFile];[h writeData:[row dataUsingEncoding:NSUTF8StringEncoding]];[h closeFile];
 if([NSFileManager.defaultManager attributesOfItemAtPath:path error:nil].fileSize>2000000)
  [NSFileManager.defaultManager removeItemAtPath:path error:nil];
#endif
 dbgButton=dbgLen=dbgMic=-1;diagFocusLost=0;dbgRetext=0;
}
void stop(NSString *reason){
 if(armed){
  diagLog(reason);
  stage(reason);
  NSMutableArray *log=[[prefs arrayForKey:@"history"] mutableCopy]?:[NSMutableArray array];
  [log insertObject:@{@"app":bid?:@"",@"result":reason,@"time":[NSDate date]} atIndex:0];
  if(log.count>40)[log removeObjectsInRange:NSMakeRange(40,log.count-40)];
  [prefs setObject:log forKey:@"history"];
 }
 armed=NO;box=nil;win=nil;app=nil;last=nil;windowTitle=nil;baseline=nil;
 status=reason;item.button.toolTip=reason;
 item.button.title=[NSString stringWithFormat:@"%@%@",keySymbol(),[prefs boolForKey:@"enabled"]?@"↑":@"Ⅱ"];
}
double now(void){return NSProcessInfo.processInfo.systemUptime;}
// WeType consumes Control before the session key state changes. Observe only
// modifier transitions at the HID layer, never intercept or replay keystrokes.
static CFMachPortRef controlTap;
static BOOL heldControl;
// The hold-to-talk key is ONE key of the user's choice (recorded, never a combination). It must be the
// same key the input method uses for dictation: Voice Send only observes it, the input method listens.
typedef struct{int code;const char *name;const char *symbol;CGEventFlags device;CGEventFlags general;}ModKey;
static const ModKey modKeys[]={
 {kVK_Control,"左 Control","⌃",NX_DEVICELCTLKEYMASK,kCGEventFlagMaskControl},
 {kVK_RightControl,"右 Control","⌃",NX_DEVICERCTLKEYMASK,kCGEventFlagMaskControl},
 {kVK_Option,"左 Option","⌥",NX_DEVICELALTKEYMASK,kCGEventFlagMaskAlternate},
 {kVK_RightOption,"右 Option","⌥",NX_DEVICERALTKEYMASK,kCGEventFlagMaskAlternate},
 {kVK_Command,"左 Command","⌘",NX_DEVICELCMDKEYMASK,kCGEventFlagMaskCommand},
 {54,"右 Command","⌘",NX_DEVICERCMDKEYMASK,kCGEventFlagMaskCommand},
 {kVK_Shift,"左 Shift","⇧",NX_DEVICELSHIFTKEYMASK,kCGEventFlagMaskShift},
 {kVK_RightShift,"右 Shift","⇧",NX_DEVICERSHIFTKEYMASK,kCGEventFlagMaskShift},
 {kVK_Function,"Fn（地球键）","fn",0,kCGEventFlagMaskSecondaryFn},
};
static const ModKey *modKey(int code){
 for(size_t k=0;k<sizeof modKeys/sizeof*modKeys;k++)if(modKeys[k].code==code)return &modKeys[k];
 return NULL;
}
static int hotCode(void){return [prefs objectForKey:@"hotkeyCode"]?(int)[prefs integerForKey:@"hotkeyCode"]:kVK_Control;}
static NSString *keyName(void){
 const ModKey *k=modKey(hotCode());
 if(k)return [NSString stringWithUTF8String:k->name];
 return [prefs stringForKey:@"hotkeyName"]?:[NSString stringWithFormat:@"键码 %d",hotCode()];
}
static NSString *keySymbol(void){const ModKey *k=modKey(hotCode());return k?[NSString stringWithUTF8String:k->symbol]:@"⌨";}
// Every modifier except the chosen one means "a combination".
static CGEventFlags otherModifiers(void){
 const ModKey *k=modKey(hotCode());
 return (kCGEventFlagMaskCommand|kCGEventFlagMaskAlternate|kCGEventFlagMaskShift|kCGEventFlagMaskControl|kCGEventFlagMaskSecondaryFn)&~(k?k->general:0);
}
static BOOL recordingKey;
// last key press that is not the hotkey (the hotkey's own repeats do not count)
double lastOtherKeyAt(void){return lastOtherKey;}
BOOL leftControl(void){return heldControl;}
static void finishRecording(int code,NSString *name){
 recordingKey=NO;
 [prefs setInteger:code forKey:@"hotkeyCode"];
 if(name.length)[prefs setObject:name forKey:@"hotkeyName"];else [prefs removeObjectForKey:@"hotkeyName"];
 heldControl=NO;stop([NSString stringWithFormat:@"快捷键已设为%@",keyName()]);
 item.button.title=[NSString stringWithFormat:@"%@↑",keySymbol()];
}
static CGEventRef controlEdge(CGEventTapProxy proxy,CGEventType type,CGEventRef event,void *ctx){
 if(type==kCGEventTapDisabledByTimeout||type==kCGEventTapDisabledByUserInput){
  heldControl=NO;
  if(armed)stop(@"按键监听暂停，已取消");
  CGEventTapEnable(controlTap,true);
  return event;
 }
 int code=(int)CGEventGetIntegerValueField(event,kCGKeyboardEventKeycode);
 CGEventFlags flags=CGEventGetFlags(event);
 const ModKey *mk=modKey(code);
 if(recordingKey){
  // The next single key pressed becomes the hotkey. Escape cancels.
  if(type==kCGEventKeyDown&&code==kVK_Escape){recordingKey=NO;stop(@"已取消设置快捷键");return event;}
  if(type==kCGEventFlagsChanged&&mk&&((mk->device?(flags&mk->device):(flags&mk->general))!=0)){finishRecording(code,nil);return event;}
  if(type==kCGEventKeyDown&&!mk&&!CGEventGetIntegerValueField(event,kCGKeyboardEventAutorepeat)){
   UniChar ch[4];UniCharCount n=0;CGEventKeyboardGetUnicodeString(event,4,&n,ch);
   NSString *name=n&&ch[0]>32?[[NSString stringWithCharacters:ch length:n] uppercaseString]:nil;
   static NSDictionary *special;special=@{@49:@"空格",@36:@"回车",@48:@"Tab",@51:@"删除",@57:@"大写锁定",@123:@"←",@124:@"→",@125:@"↓",@126:@"↑",
    @122:@"F1",@120:@"F2",@99:@"F3",@118:@"F4",@96:@"F5",@97:@"F6",@98:@"F7",@100:@"F8",@101:@"F9",@109:@"F10",@103:@"F11",@111:@"F12"};
   finishRecording(code,special[@(code)]?:name);return event;
  }
  return event;
 }
 if(code!=hotCode()){
  if(type==kCGEventKeyDown)lastOtherKey=now();
  return event;
 }
 if(type==kCGEventFlagsChanged&&mk){
  // Left/right variants are told apart by the device bits; Fn has none and uses its flag.
  heldControl=mk->device?(flags&mk->device)!=0:(flags&mk->general)!=0;
  if(heldControl&&armed&&up)stop(@"再次按键，已取消");
 }else if(type==kCGEventKeyDown&&!mk){
  if(!CGEventGetIntegerValueField(event,kCGKeyboardEventAutorepeat)){heldControl=YES;if(armed&&up)stop(@"再次按键，已取消");}
 }else if(type==kCGEventKeyUp&&!mk){
  heldControl=NO;
 }
 return event;
}
static void startControlTap(void){
 CFMachPortRef next=CGEventTapCreate(kCGHIDEventTap,kCGHeadInsertEventTap,kCGEventTapOptionListenOnly,CGEventMaskBit(kCGEventFlagsChanged)|CGEventMaskBit(kCGEventKeyDown)|CGEventMaskBit(kCGEventKeyUp),controlEdge,NULL);
 if(!next){if(!controlTap){stop(@"请允许 Voice Send 监控输入");stage(status);}return;}
 CFMachPortRef previous=controlTap;
 controlTap=next;
 CFRunLoopSourceRef source=CFMachPortCreateRunLoopSource(NULL,controlTap,0);
 CFRunLoopAddSource(CFRunLoopGetMain(),source,kCFRunLoopCommonModes);
 CFRelease(source);
 if(previous){CFMachPortInvalidate(previous);CFRelease(previous);}
 else stop([NSString stringWithFormat:@"就绪 · 按住%@说话",keyName()]);
}
// WeType periodically installs a fresh filter. Reconnect our read-only
// observer only if that specific filter is ahead of us.
static void maintainControlTap(void){
 if(!controlTap||!CGEventTapIsEnabled(controlTap)||!allowed(NSWorkspace.sharedWorkspace.frontmostApplication.bundleIdentifier))return;
 CGEventTapInformation taps[128];uint32_t count=0;
 if(CGGetEventTapList(128,taps,&count)!=kCGErrorSuccess)return;
 for(uint32_t i=0;i<MIN(count,128);i++){
  CGEventTapInformation t=taps[i];
  if(t.tapPoint!=kCGHIDEventTap||!t.enabled||!(t.eventsOfInterest&CGEventMaskBit(kCGEventFlagsChanged)))continue;
  if(t.tappingProcess==getpid())return;
  if(t.options==kCGEventTapOptionDefault&&[[NSRunningApplication runningApplicationWithProcessIdentifier:t.tappingProcess].bundleIdentifier isEqual:@"com.tencent.inputmethod.wetype"]){
   startControlTap();return;
  }
 }
}
NSString *intrWhy;   // why the last interrupted() said YES, for the diagnostics log only
#ifdef SIMULATION
#include "Simulation.h"
#endif
#ifndef SIMULATION
BOOL interrupted(void){
 intrWhy=nil;
 if(!allowed(bid)){intrWhy=@"应用不在允许列表";return YES;}
 if(NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier!=pid){intrWhy=@"最前应用变了";return YES;}
 double elapsed=now()-start;
 if(lastOtherKey>=start){intrWhy=@"按了其他键";return YES;}
 for(NSNumber *type in @[@(kCGEventLeftMouseDown),@(kCGEventRightMouseDown),@(kCGEventOtherMouseDown)])
  if(CGEventSourceSecondsSinceLastEventType(kCGEventSourceStateCombinedSessionState,type.intValue)<elapsed){intrWhy=@"点了鼠标";return YES;}
 if((CGEventSourceFlagsState(0)&otherModifiers())!=0){intrWhy=@"按了其他修饰键";return YES;}
 return NO;
}
#endif
#include "Attachments.h"
BOOL sameTarget(void){
 return (!browser(bid)||[initialURL isEqual:documentAddress(box)])&&!interrupted()&&[win isEqual:get(app,@"AXFocusedWindow")]&&[windowTitle isEqual:(get(win,@"AXTitle")?:@"")]&&[box isEqual:get(app,@"AXFocusedUIElement")]&&editor(box,bid);
}
BOOL ready(double t,NSString *s,int active){
 if(active!=0||!heard){lastChange=t;return NO;}
 if(![s isEqual:last]){last=s;lastChange=t;return NO;}
 return s.length&&![s isEqual:baseline]&&t-lastChange>=[prefs doubleForKey:@"delay"];
}
// No time limit while Control is held. A pause in speaking is fine; only a long
// silence with no release event counts as a lost key-up. After release, the wait
// for the transcript grows with how long the user spoke.
static const double heldSilenceLimit=15.0;
static double settleLimit(double base){return base+MIN(MAX(up-start,0)*0.5,24);}
#include "Wechat.h"
void tick(void){
 static double focusLostAt,winNilAt;
 static int sameFail;
#ifndef SIMULATION
 maintainControlTap();
#endif
#ifndef SIMULATION
 // Electron/Chromium only keeps the accessibility tree of its web content up to date while an
 // assistive client is "present". DeepSeek Harness sometimes returned an empty, stale input box
 // without this, so switch it on (once per process) whenever DeepSeek is frontmost.
 {
  static pid_t enabledPid;
  NSRunningApplication *fp=NSWorkspace.sharedWorkspace.frontmostApplication;
  if([fp.bundleIdentifier isEqual:DS]&&fp.processIdentifier!=enabledPid){
   enabledPid=fp.processIdentifier;
   AXUIElementRef ax=AXUIElementCreateApplication(enabledPid);
   AXUIElementSetAttributeValue(ax,CFSTR("AXManualAccessibility"),kCFBooleanTrue);
   AXUIElementSetAttributeValue(ax,CFSTR("AXEnhancedUserInterface"),kCFBooleanTrue);
   CFRelease(ax);
  }
 }
#endif
 BOOL down=leftControl(),edge=down&&!wasDown;wasDown=down;
 double t=now();
 if(edge){
  focusLostAt=winNilAt=0;sameFail=0;stop(@"就绪");
#ifdef SIMULATION
  bid=testApp;
#else
  NSRunningApplication *p=NSWorkspace.sharedWorkspace.frontmostApplication;
  bid=p.bundleIdentifier;pid=p.processIdentifier;
#endif
  if(!allowed(bid))return;
  armed=YES;stage([NSString stringWithFormat:@"已检测到%@",keyName()]);
  start=t;session=t;target=nil;initial=(Layout){0};dbgFrames=dbgInk0=dbgInkLast=dbgInkMax=0;pending=NO;shotAt=seen=0;lastChange=up=0;heard=NO;
  if(interrupted())return stop(@"组合键，保留文字");
  // WeType can start before our first poll. Require active input during the hold
  // and a confirmed stop after release, while keeping the empty-draft guard.
  if(mic()<0)return stop(@"无法确认麦克风状态");
#ifdef SIMULATION
  app=fakeApp;
#else
  app=CFBridgingRelease(AXUIElementCreateApplication(pid));
  AXUIElementSetMessagingTimeout((__bridge AXUIElementRef)app,0.25);
#endif
  win=get(app,@"AXFocusedWindow");
  if(!win)return stop(@"请检查窗口及控制权限");
  windowTitle=get(win,@"AXTitle")?:@"";
  armed=YES;
 }
 if(!armed)return;
 if(interrupted())return stop([NSString stringWithFormat:@"按键或窗口变化，已取消（%@）",intrWhy]);
 {
  // A busy Electron app can miss our 0.25 s accessibility timeout. A missing answer is not a window
  // change: wait up to one second for a real answer, and only a different window cancels.
  id fw=get(app,@"AXFocusedWindow");
  if(!fw){if(!winNilAt)winNilAt=t;if(t-winNilAt<1.0)return;return stop(@"读不到焦点窗口，已取消");}
  winNilAt=0;
  if(![win isEqual:fw])return stop(@"按键或窗口变化，已取消（焦点窗口变了）");
 }
 if([bid isEqual:WX])return wxTick(down,t);
 if(!box){
  if(!down)return stop(@"短按不发送");
  if(t-start<0.08)return;
  id f=get(app,@"AXFocusedUIElement");
  if(!editor(f,bid)&&[@[@"AXTextField",@"AXTextArea",@"AXComboBox",@"AXSearchField"] containsObject:get(f,@"AXRole")])return stop(@"其他输入框正在使用");
  if(browser(bid)){if(!webEditor(f))return stop(@"请先点击支持的 AI 网页输入框");initialURL=documentAddress(f);}
  box=editor(f,bid)?f:(builtins[bid]?unique(win,bid,NO,60):nil);
  if(!box||!value(box))return stop(@"无法确认唯一聊天框");
  // Existing text (a pasted link, a draft) is allowed. Only a change after the dictation can trigger sending.
  baseline=value(box);
  if(!attachmentClear(box,bid))return stop(@"检测到附件或无法核对，请手动发送");
  if(interrupted())return stop([NSString stringWithFormat:@"定位时按键或窗口已变化（%@）",intrWhy]);
  if(!leftControl())return stop(@"定位时按键已松开");
  if(![get(box,@"AXFocused") boolValue]){
   AXUIElementSetAttributeValue((__bridge AXUIElementRef)box,kAXFocusedAttribute,kCFBooleanTrue);
   if(!sameTarget())return;
  }
  item.button.title=@"⌃…";stage(@"已定位空白输入框");
 }
 // A missing AX result can be transient. Never resume on another element.
 id focused=get(app,@"AXFocusedUIElement");
 if(![windowTitle isEqual:(get(win,@"AXTitle")?:@"")])return stop(@"窗口标题变化，已取消");
 if(browser(bid)&&![initialURL isEqual:documentAddress(box)])return stop(@"网页已变化，取消发送");
 if(!focused&&([bid isEqual:GPT]||[bid isEqual:Claude]||[bid isEqual:Gemini]||browser(bid)||[bid isEqual:Lark]||[bid isEqual:DS]||[bid isEqual:@"com.meta.endo"])){
  if(!focusLostAt){focusLostAt=t;diagFocusLost++;}
  if(t-focusLostAt<0.25){lastChange=t;return;}
  return stop(@"未恢复输入焦点，已取消");
 }
 if(focusLostAt&&t-focusLostAt>=0.25)return stop(@"焦点恢复超时，已取消");
 focusLostAt=0;
 if(![box isEqual:focused]||!editor(box,bid)||interrupted())return stop(@"焦点或对话变化，已取消");
 int active=mic();
 dbgMic=active;dbgLen=(int)value(box).length;
 if(active<0)return stop(@"无法确认麦克风状态");
 if(down&&heard&&!active&&t-start>0.55){if(!lastChange)lastChange=t;if(t-lastChange>heldSilenceLimit){heldControl=NO;return stop(@"长时间无声且未检测到松手，保留文字");}}else if(down)lastChange=0;
 if(down){if(!heard&&active==1)stage(@"已确认微信输入法收音");heard|=active==1;return;}
 if(!up){up=t;lastChange=t;if(t-start<0.55)return stop(@"按住时间太短");if(!heard)return stop(@"未检测到微信输入法收音");stage(@"已松手，等待转写");}
 if(t-up>settleLimit(6))return stop(active?@"微信输入法仍在收音":(!value(box).length||[value(box) isEqual:baseline])?@"未检测到新文字":@"文字未稳定或没有可用发送按钮");
 if(!ready(t,value(box),active))return;
 id b=sendButton(box,bid);
 dbgButton=b?1:0;
 if(!b)return;
 if(!attachmentClear(box,bid))return stop(@"附件状态不明确，请手动发送");
 if(!sameTarget()){
  // One missed accessibility answer must not cancel a send: retry for about 0.3 s first.
  if(++sameFail<8)return;
  return stop(@"发送前检查：窗口、焦点或输入框已变化，已取消");
 }
 if(![value(box) isEqual:last]){
  // The input method can still be committing text, or the app re-renders the box. Do not give up:
  // wait for the text to settle again (the overall limit after release still applies).
  dbgRetext++;last=value(box);lastChange=t;return;
 }
 if(mic()!=0)return stop(@"发送前检查：麦克风仍在收音，已取消");
 if(!matchesButton(b,bid))return stop(@"发送前检查：发送按钮状态变化，已取消");
 if(interrupted())return stop(@"发送前检查：检测到键盘鼠标操作，已取消");
 AXError result=AXUIElementPerformAction((__bridge AXUIElementRef)b,kAXPressAction);
 stop(result==0?@"已点击发送":@"点击失败，请手动发送");
}
#import <ServiceManagement/ServiceManagement.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
void configure(void){
 NSMutableDictionary *supported=browserApps().mutableCopy;
 [supported addEntriesFromDictionary:@{Gemini:@"Gemini",GPT:@"ChatGPT",Claude:@"Claude",Lark:@"飞书",WX:@"微信",DS:@"DeepSeek",@"com.meta.endo":@"Muse"}];builtins=supported;
 [prefs registerDefaults:@{@"allow.com.meta.endo":@YES,@"allow.com.google.Chrome":@YES,@"allow.com.google.GeminiMacOS":@YES,@"enabled":@YES,@"delay":@0.8,@"allow.com.openai.codex":@YES,@"allow.com.anthropic.claudefordesktop":@YES,@"allow.com.electron.lark":@YES,@"allow.com.deepseek.dsh":@YES,@"allow.com.tencent.xinWeChat":@NO}];
}
NSString *check(NSString *bundle){
 NSRunningApplication *p=[NSRunningApplication runningApplicationsWithBundleIdentifier:bundle].firstObject;
 if(!p)return @"未运行";
 id a=CFBridgingRelease(AXUIElementCreateApplication(p.processIdentifier));
 if(!get(a,@"AXRole"))return @"未获控制权限";
 id w=get(a,@"AXFocusedWindow")?:[get(a,@"AXWindows") firstObject];
 if(!w)return @"没有可用窗口";
 if([bundle isEqual:WX])return CGPreflightScreenCaptureAccess()?@"仅在按住时检查画面":@"需屏幕录制权限";
 id e=unique(w,bundle,NO,60);
 if(!e)return @"未识别唯一聊天框";
 if(!value(e))return @"无法读取输入状态";
 if([bundle isEqual:Lark]&&larkPrompt(e,get(e,@"AXValue")))return @"已识别空白输入框与占位提示";
 return sendButton(e,bundle)?@"已识别输入框和发送按钮":@"已识别输入框";
}
@interface Controller:NSObject<NSMenuDelegate,NSApplicationDelegate>
@end
@implementation Controller
#include "Settings.h"
-(BOOL)applicationShouldHandleReopen:(NSApplication*)sender hasVisibleWindows:(BOOL)flag{
 [self showSettings:nil];return NO;
}
-(void)permissions:(id)sender{
 [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"]];
 [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[NSBundle.mainBundle.bundleURL]];
}
-(void)screen:(id)sender{
 if(!CGPreflightScreenCaptureAccess())CGRequestScreenCaptureAccess();
 [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"]];
}
-(NSMenuItem*)line:(NSString*)text command:(SEL)sel data:(id)data checked:(BOOL)on{
 NSMenuItem *row=[item.menu addItemWithTitle:text action:sel keyEquivalent:@""];
 row.target=self;row.representedObject=data;row.state=on;return row;
}
-(void)menuNeedsUpdate:(NSMenu*)menu{
 [menu removeAllItems];
 [self line:@"打开设置…" command:@selector(showSettings:) data:nil checked:NO];
 [self line:@"启用自动发送" command:@selector(toggle:) data:@"enabled" checked:[prefs boolForKey:@"enabled"]];
 [self line:status command:NULL data:nil checked:NO];
 [menu addItem:NSMenuItem.separatorItem];
 [self line:[NSString stringWithFormat:@"按住%@说话，松手发送",keyName()] command:NULL data:nil checked:NO];
 [self line:recordingKey?@"请按下想用的键（Esc 取消）…":@"更改快捷键…（需与输入法听写键一致）" command:@selector(recordKey:) data:nil checked:NO];
 if(hotCode()!=kVK_Control)[self line:@"恢复默认快捷键（左 Control）" command:@selector(resetKey:) data:nil checked:NO];
 NSMutableDictionary *apps=builtins.mutableCopy;
 [apps addEntriesFromDictionary:[prefs dictionaryForKey:@"added"]?:@{}];
 for(NSString *key in [apps keysSortedByValueUsingSelector:@selector(localizedStandardCompare:)]){
  NSString *pref=[@"allow." stringByAppendingString:key];
  [self line:apps[key] command:@selector(toggle:) data:pref checked:[prefs boolForKey:pref]];
 }
 [self line:@"添加应用…" command:@selector(add:) data:nil checked:NO];
 [menu addItem:NSMenuItem.separatorItem];
 NSMenu *delays=[NSMenu new];
 [self line:@"文字稳定后等待" command:NULL data:nil checked:NO].submenu=delays;
 for(NSNumber *n in @[@0.5,@0.8,@1.2,@2.0]){
  NSMenuItem *m=[delays addItemWithTitle:[NSString stringWithFormat:@"%.1f 秒",n.doubleValue] action:@selector(delay:) keyEquivalent:@""];
  m.target=self;m.representedObject=n;m.state=n.doubleValue==[prefs doubleForKey:@"delay"];
 }
 [self line:@"检查应用权限与输入框…" command:@selector(diagnose:) data:nil checked:NO];
 [self line:@"打开控制权限设置…" command:@selector(permissions:) data:nil checked:NO];
 [self line:@"微信窗口读取权限…" command:@selector(screen:) data:nil checked:NO];
 [self line:@"登录时启动" command:@selector(login:) data:nil checked:SMAppService.mainAppService.status==SMAppServiceStatusEnabled];
 [menu addItem:NSMenuItem.separatorItem];
 [menu addItemWithTitle:@"退出 Voice Send" action:@selector(terminate:) keyEquivalent:@""];
}
-(void)resetKey:(id)sender{
 recordingKey=NO;[prefs removeObjectForKey:@"hotkeyCode"];[prefs removeObjectForKey:@"hotkeyName"];
 heldControl=NO;stop(@"快捷键已恢复为左 Control");[self refreshSettings];
}
-(void)recordKey:(id)sender{
 recordingKey=YES;stop(@"请按下想用的单个键（Esc 取消）");
 item.button.title=@"⌨…";[self refreshSettings];
}
-(void)toggle:(NSMenuItem*)m{
 [prefs setBool:!m.state forKey:m.representedObject];stop(@"已更新设置");
}
-(void)delay:(NSMenuItem*)m{[prefs setObject:m.representedObject forKey:@"delay"];stop(@"已更新延迟");}
-(void)add:(id)sender{
 stop(@"添加应用");[NSApp activateIgnoringOtherApps:YES];
 NSOpenPanel *p=NSOpenPanel.openPanel;
 p.allowedContentTypes=@[UTTypeApplicationBundle];p.directoryURL=[NSURL fileURLWithPath:@"/Applications"];
 p.message=@"只选择聊天软件。新增应用需先点入空白聊天框，并有可识别的发送按钮。";
 if([p runModal]!=NSModalResponseOK)return;
 NSString *key=[NSBundle bundleWithURL:p.URL].bundleIdentifier;
 if(!key)return;
 if(!builtins[key]){
  NSMutableDictionary *extra=([prefs dictionaryForKey:@"added"]?:@{}).mutableCopy;
  extra[key]=p.URL.lastPathComponent.stringByDeletingPathExtension;[prefs setObject:extra forKey:@"added"];
 }
 [prefs setBool:YES forKey:[@"allow." stringByAppendingString:key]];stop(@"已加入白名单");
}
-(void)notice:(NSString*)title body:(NSString*)body{
 [NSApp activateIgnoringOtherApps:YES];
 NSAlert *alert=[NSAlert new];alert.messageText=title;alert.informativeText=body;[alert runModal];
}
-(void)diagnose:(id)sender{
 stop(@"已检查应用");
 NSMutableArray *rows=[NSMutableArray array];
 for(NSString *key in builtins)if(allowed(key)){
  NSDictionary *entry=[prefs dictionaryForKey:[@"last." stringByAppendingString:key]];
  NSString *note=entry?[NSString stringWithFormat:@"（上次%@）",entry[@"state"]]:@"";
  [rows addObject:[NSString stringWithFormat:@"%@　%@%@",builtins[key],check(key),note]];
 }
 [self notice:@"Voice Send · 当前窗口" body:rows.count?[[rows componentsJoinedByString:@"\n"] stringByAppendingString:@"\n\n检查不会发送消息。部分按钮只在输入文字后出现。"]:@"请先启用自动发送并勾选应用。"];
}
-(void)login:(NSMenuItem*)m{
 NSError *err=nil;SMAppService *svc=SMAppService.mainAppService;
 BOOL ok=m.state?[svc unregisterAndReturnError:&err]:[svc registerAndReturnError:&err];
 if(!ok||svc.status==SMAppServiceStatusRequiresApproval)[self notice:@"登录时启动" body:err.localizedDescription?:@"请在系统设置的登录项中允许 Voice Send。"];
}
@end
#ifndef TESTING
int main(int argc,char**argv){@autoreleasepool{
 prefs=NSUserDefaults.standardUserDefaults;configure();
 if(argc==2&&!strcmp(argv[1],"--check")){
  for(NSString *key in builtins)NSLog(@"%@ %@",builtins[key],check(key));return 0;
 }
 [NSApplication sharedApplication];
 for(NSRunningApplication *other in [NSRunningApplication runningApplicationsWithBundleIdentifier:NSBundle.mainBundle.bundleIdentifier]){
  if(other.processIdentifier!=getpid()){
   NSAlert *alert=[NSAlert new];alert.messageText=@"Voice Send 已在运行";alert.informativeText=other.bundleURL.path;[alert runModal];return 1;
  }
 }
 Controller * __attribute__((objc_precise_lifetime)) handler=[Controller new];
 item=[NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
 item.menu=[NSMenu new];item.menu.delegate=handler;NSApp.delegate=handler;
 stop(@"就绪 · 仅对白名单内空白聊天框生效");
 if(![prefs boolForKey:@"loginSetup"]){
  NSError *err=nil;
  if([SMAppService.mainAppService registerAndReturnError:&err])[prefs setBool:YES forKey:@"loginSetup"];
  else stop(@"登录启动未启用，请在菜单中检查");
 }
 [NSWorkspace.sharedWorkspace.notificationCenter addObserverForName:NSWorkspaceDidActivateApplicationNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){if(armed)stop(@"应用切换，已取消");}];
 startControlTap();
 [NSTimer scheduledTimerWithTimeInterval:5 repeats:YES block:^(NSTimer *timer){if((!controlTap||!CGEventTapIsEnabled(controlTap))&&AXIsProcessTrusted()){
  heldControl=NO;
  if(armed)stop(@"控制权限已变更，取消本次输入");
  startControlTap();
 }}];
 NSTimer *poll=[NSTimer timerWithTimeInterval:0.04 repeats:YES block:^(NSTimer *timer){tick();}];
 [NSRunLoop.mainRunLoop addTimer:poll forMode:NSRunLoopCommonModes];
 if([NSProcessInfo.processInfo.arguments containsObject:@"--verify-install"]){
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{
   NSMutableDictionary *report=[NSMutableDictionary dictionary];
   for(NSString *key in builtins)if(allowed(key))report[key]=check(key);
   report[@"login"]=@(SMAppService.mainAppService.status);
   report[@"keyTap"]=@(controlTap&&CGEventTapIsEnabled(controlTap));report[@"visible"]=@(item.visible);report[@"screen"]=@(CGPreflightScreenCaptureAccess());
   report[@"control"]=@(AXIsProcessTrusted());
   [prefs setObject:report forKey:@"installCheck"];
  });
 }
 if(![NSProcessInfo.processInfo.arguments containsObject:@"--background"]&&![NSProcessInfo.processInfo.arguments containsObject:@"--verify-install"]){
  dispatch_async(dispatch_get_main_queue(),^{[handler showSettings:nil];});
 }
 [NSApp run];return 0;
}}
#endif
