// Divider detection adapted from BiboyQG/WeChat-MCP, wechat_vision.py (MIT).
// A single foreground WeChat window, only during a physical hold. No disk I/O.
#import <ScreenCaptureKit/ScreenCaptureKit.h>
typedef struct {int x,y,header;uint64_t identity;int ink;BOOL caret;} Layout;
static int lineAt(const unsigned char *p,int w,int a,int b,int first,int end,int step,int stride){
 for(int i=first;i!=end;i+=step){
  int edges=0,n=0;
  for(int j=a;j<b;j+=3){
   int k=stride==1?j*w+i:i*w+j;
   edges+=abs(p[k]-p[k-stride])>=4||abs(p[k]-p[k+stride])>=4;n++;
  }
  if(n>30&&edges>n*(stride==1?.62:.78))return i;
 }
 return 0;
}
static Layout layout(const unsigned char *p,int w,int h){
 Layout l={0};if(w<700||h<500)return l;
 int nav=lineAt(p,w,50,h-30,44,106,1,1);
 if(!nav)return l;
 int x=lineAt(p,w,45,h-25,nav+64,w-235,1,1);
 if(!x)return l;
 int header=lineAt(p,w,x+14,w-18,38,97,1,w);
 int y=lineAt(p,w,x+14,w-18,h-96,MAX(header+48,h/2),-1,w);
 if(!header||!y)return l;
 l.x=x;l.y=y;l.header=header;
 int bg=p[(header/2)*w+x+10],glyphs=0;
 for(int j=10;j<header-6;j++)for(int i=x+16;i<MIN(x+212,w-60);i++){
  int bit=abs(p[j*w+i]-bg)>55;
  glyphs+=bit;l.identity=l.identity*31+bit;
 }
 if(glyphs<15)return (Layout){0};
 // WeChat 4.2.1 starts text just below the divider, with controls in the bottom 56pt.
 bg=p[(y+50)*w+x+8];
 int left=w,right=0,top=h,bottom=0;
 for(int j=y+5;j<h-56;j++)for(int i=x+10;i<w-17;i++)if(abs(p[j*w+i]-bg)>40){
  left=MIN(left,i);right=MAX(right,i);top=MIN(top,j);bottom=MAX(bottom,j);l.ink++;
 }
 l.caret=left>=x+16&&left<=x+26&&right-left<=1&&top<=y+20&&bottom-top>=12&&bottom-top<=25;
 if(l.caret)l.ink=0;
 return l;
}
// The divider above the input moves when the draft grows (seen on a real machine:
// 853 -> 883 during a long dictation), so only the left edge, title bar and the
// conversation title are required to stay the same (the divider moves a lot with long text,
// images or scrolling, up to 195 seen on a real machine).
static BOOL compatible(Layout a,Layout b){
 return a.x&&a.identity==b.identity&&a.x==b.x&&a.header==b.header;
}
static Layout initial;
static SCWindow *target;
static double shotAt,seen,session;
static int dbgFrames,dbgInk0,dbgInkLast,dbgInkMax;
static BOOL pending;
static CGRect boundsOf(id window){
 CGPoint p;CGSize s;
 id a=get(window,@"AXPosition"),b=get(window,@"AXSize");
 if(!a||!b||!AXValueGetValue((__bridge AXValueRef)a,kAXValueCGPointType,&p)||!AXValueGetValue((__bridge AXValueRef)b,kAXValueCGSizeType,&s))return CGRectZero;
 return (CGRect){p,s};
}
static BOOL holding(void){
 return leftControl()&&[NSWorkspace.sharedWorkspace.frontmostApplication.bundleIdentifier isEqual:WX];
}
static BOOL wxWindow(void){
 return [win isEqual:get(app,@"AXFocusedWindow")]&&[windowTitle isEqual:(get(win,@"AXTitle")?:@"")]&&(!target||CGRectEqualToRect(target.frame,boundsOf(win)));
}
static void frame(CGImageRef image){
 int w=CGImageGetWidth(image),h=CGImageGetHeight(image);
 if(w!=round(target.frame.size.width)||h!=round(target.frame.size.height))return stop(@"微信窗口尺寸变化");
 NSMutableData *pixels=[NSMutableData dataWithLength:(NSUInteger)w*h];
 CGColorSpaceRef gray=CGColorSpaceCreateDeviceGray();
 CGContextRef ctx=CGBitmapContextCreate(pixels.mutableBytes,w,h,8,w,gray,(CGBitmapInfo)kCGImageAlphaNone);
 CGColorSpaceRelease(gray);if(!ctx)return stop(@"无法检查微信窗口");
 CGContextDrawImage(ctx,CGRectMake(0,0,w,h),image);CGContextRelease(ctx);
 Layout l=layout(pixels.bytes,w,h);
 if(!l.x)return stop(@"未识别微信聊天分区，请手动发送");
 dbgFrames++;dbgInkLast=l.ink;dbgInkMax=MAX(dbgInkMax,l.ink);
 if(!initial.x){
  dbgInk0=l.ink;initial=l;
  if(!holding()||interrupted()||!wxWindow())return stop(@"已取消");
  if(l.caret){item.button.title=@"⌃…";return;}
  // With existing text, click the empty area near the bottom of the input box so the caret lands at the end.
  CGFloat dy=l.ink>5?target.frame.size.height-86-l.y:20;
  CGPoint pt=CGPointMake(target.frame.origin.x+l.x+42,target.frame.origin.y+l.y+dy);
  for(int i=1;i<=2;i++){
   CGEventRef click=CGEventCreateMouseEvent(NULL,i,pt,kCGMouseButtonLeft);
   CGEventSetFlags(click,0);CGEventPostToPid(pid,click);CFRelease(click);
  }
  item.button.title=@"⌃…";
 }else if(!compatible(initial,l))return stop([NSString stringWithFormat:@"微信对话或布局变化（左边界%d→%d 分隔线%d→%d 标题栏%d→%d 标题%@）",initial.x,l.x,initial.y,l.y,initial.header,l.header,initial.identity==l.identity?@"相同":@"不同"]);
 // The input box scrolls when the content gets long, so the latest frame can show less ink than
 // at the start. Any clear change from the starting frame means something was dictated.
 else if(heard&&abs(l.ink-initial.ink)>55)seen=now();
 else seen=0;
}
static void wxTick(BOOL down,double t){
 if(!wxWindow())return stop(@"微信窗口变化");
 int active=mic();
 if(active<0)return stop(@"无法确认微信收音");
 if(!down){
  if(!up){
   up=t;lastChange=t;
   if(!heard||!seen||t-seen>0.5||t-start<0.55)return stop([NSString stringWithFormat:@"按住期间未确认新文字，请手动发送（起始%d 最后%d 最大%d 帧数%d 听到收音%d）",dbgInk0,dbgInkLast,dbgInkMax,dbgFrames,heard]);
  }
  if(t-up>settleLimit(5))return stop(@"微信输入超时");
  if(active){lastChange=t;return;}
  if(t-lastChange<[prefs doubleForKey:@"delay"])return;
  if(interrupted()||!wxWindow()||mic()||leftControl())return stop(@"已取消");
  // Return posted to WeChat is ignored (verified on a real machine). Clicking the
  // green send button, anchored to the window's bottom-right corner, works.
  CGRect wf=target.frame;
  CGPoint bp=CGPointMake(wf.origin.x+wf.size.width-49,wf.origin.y+wf.size.height-35);
  BOOL onScreen=NO;
  for(NSScreen *sc in NSScreen.screens){
   CGFloat top=NSScreen.screens.firstObject.frame.size.height-NSMaxY(sc.frame);
   if(CGRectContainsPoint(CGRectMake(sc.frame.origin.x,top,sc.frame.size.width,sc.frame.size.height),bp))onScreen=YES;
  }
  if(!onScreen)return stop(@"微信发送按钮不在屏幕内，请手动发送");
  CGEventRef here=CGEventCreate(NULL);CGPoint back=CGEventGetLocation(here);CFRelease(here);
  CGEventRef mv=CGEventCreateMouseEvent(NULL,kCGEventMouseMoved,bp,kCGMouseButtonLeft);CGEventPost(kCGSessionEventTap,mv);CFRelease(mv);
  usleep(120000);
  // Freshly dictated text can still be uncommitted input-method text, in which case the first
  // click only commits it. A second click after a pause sends it; if the first click already
  // sent the message the box is empty and the send button is disabled, so the second is harmless.
  for(int round=0;round<2;round++){
   for(int i=0;i<2;i++){
    CGEventRef ck=CGEventCreateMouseEvent(NULL,i==0?kCGEventLeftMouseDown:kCGEventLeftMouseUp,bp,kCGMouseButtonLeft);
    CGEventSetFlags(ck,0);CGEventSetIntegerValueField(ck,kCGMouseEventClickState,1);CGEventPost(kCGSessionEventTap,ck);CFRelease(ck);
    usleep(60000);
   }
   if(round==0)usleep(700000);
  }
  CGWarpMouseCursorPosition(back);
  return stop([NSString stringWithFormat:@"已点击微信发送按钮，请确认结果（点击位置%.0f,%.0f 窗口%.0f,%.0f %.0fx%.0f 最前应用%@）",bp.x,bp.y,wf.origin.x,wf.origin.y,wf.size.width,wf.size.height,NSWorkspace.sharedWorkspace.frontmostApplication.bundleIdentifier]);
 }
 if(heard&&!active){
  if(!lastChange)lastChange=t;
  if(t-lastChange>heldSilenceLimit){heldControl=NO;stop(@"微信长时间无声且未检测到松手");}
  return;
 }
 lastChange=0;heard|=active==1;
 if(pending||t-shotAt<0.18||t-start<0.14||!holding())return;
 double token=session;pending=YES;shotAt=t;
 if(!target){
  CGRect rect=boundsOf(win);
  [SCShareableContent getShareableContentExcludingDesktopWindows:YES onScreenWindowsOnly:YES completionHandler:^(SCShareableContent *s,NSError *err){
   dispatch_async(dispatch_get_main_queue(),^{
    if(!armed||session!=token||![bid isEqual:WX])return;
    pending=NO;shotAt=0;
    if(!holding()||interrupted())return;
    for(SCWindow *w in s.windows)if(w.owningApplication.processID==pid&&w.windowLayer==0&&CGRectEqualToRect(w.frame,rect)){
     if(target)return stop(@"微信窗口不唯一");target=w;
    }
    if(!target)stop(@"请检查微信窗口及屏幕录制权限");
   });
  }];
  return;
 }
 SCContentFilter *filter=[[SCContentFilter alloc]initWithDesktopIndependentWindow:target];
 SCStreamConfiguration *cfg=[SCStreamConfiguration new];cfg.width=round(target.frame.size.width);cfg.height=round(target.frame.size.height);cfg.showsCursor=NO;cfg.ignoreShadowsSingleWindow=YES;
 if(!holding()||interrupted())return stop(@"已取消");
 [SCScreenshotManager captureImageWithFilter:filter configuration:cfg completionHandler:^(CGImageRef img,NSError *err){
  if(img)CGImageRetain(img);
  dispatch_async(dispatch_get_main_queue(),^{
   if(armed&&session==token&&[bid isEqual:WX]){
    pending=NO;
    if(holding()&&!interrupted()&&wxWindow()){
     if(img)frame(img);else stop(@"微信窗口读取失败");
    }
   }
   if(img)CGImageRelease(img);
  });
 }];
}
