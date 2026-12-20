#define TESTING
#define SIMULATION
#import "../src/VoiceSend.m"
int main(){@autoreleasepool{
 prefs=[[NSUserDefaults alloc]initWithSuiteName:@"local.voicesend.matrix"];configure();
 [prefs setObject:@{@"com.meta.endo":@"Muse"} forKey:@"added"];
 [prefs setBool:YES forKey:@"allow.com.meta.endo"];
 for(NSString *k in @[GPT,Claude,Gemini,Lark,@"com.meta.endo"]){
 testApp=k;
 for(int i=0;i<17;i++){
  BOOL isLark=[k isEqual:Lark],gem=[k isEqual:Gemini],cl=[k isEqual:Claude];
  NSMutableDictionary *button=[@{@"AXRole":@"AXButton",@"AXEnabled":@YES,@"AXDescription":gem?@"提交":cl?@"Send message":@"发送",@"AXIdentifier":gem?@"send_button":@"",@"AXDOMClassList":@[@"send-button-container",@"send-button-container--disable"]} mutableCopy];
  NSMutableDictionary *region=[@{@"AXRole":gem?@"AXScrollArea":@"AXGroup",@"AXDOMClassList":@[@"lark__editor--chat"],@"AXChildren":@[button]} mutableCopy];id ancestor=region;
  int levels=cl?6:[k isEqual:GPT]?1:2;
  for(int j=1;j<levels;j++)ancestor=@{@"AXParent":ancestor};
  NSMutableDictionary *f=[@{@"AXRole":@"AXTextArea",@"AXDOMClassList":isLark?@[@"editor-kit-container"]:@[@"ProseMirror"],@"AXDescription":gem?@"问问 Gemini":cl?@"Prompt":@"使用 ChatGPT 工作",@"AXValue":i==1?@"草稿":isLark?@"发送给 本地接收器":@"",@"AXFocused":@YES,@"AXParent":ancestor} mutableCopy];
  fakeApp=@{@"AXFocusedWindow":@{@"AXTitle":@"模拟"},@"AXFocusedUIElement":f};
  if(i==13)region[@"AXChildren"]=@[button,@{@"AXRole":@"AXImage"}];
  if(i==14)region[@"AXChildren"]=@[button,@{@"AXRole":@"AXButton",@"AXDescription":@"Remove attachment"}];
  if(i==15)[region removeObjectForKey:@"AXChildren"];
  clicks=0;interruption=NO;held=YES;recording=0;clockTime=100;tick();
  clockTime+=.17;recording=i!=3;
  
  tick();
  if(i>=8&&i<13){
 id saved=app;
 app=fakeApp=@{@"AXFocusedWindow":get(app,@"AXFocusedWindow")};
 if(i==10)app=fakeApp=@{@"AXFocusedWindow":get(saved,@"AXFocusedWindow"),@"AXFocusedUIElement":@{@"AXRole":@"AXMenu"}};
 if(i==11)app=fakeApp=@{@"AXFocusedWindow":get(saved,@"AXFocusedWindow"),@"AXFocusedUIElement":@{@"AXRole":@"AXTextField"}};
 for(int j=0;j<(i==9?14:3);j++){clockTime+=.04;tick();}
 app=fakeApp=saved;clockTime+=.04;tick();
 if(i==12)interruption=YES;
 }
 if(i!=2)clockTime+=1;
  if(i!=4){f[@"AXValue"]=@"转写完成";button[@"AXDOMClassList"]=@[@"send-button-container"];}
  if(i==16)region[@"AXChildren"]=@[button,@{@"AXRole":@"AXGroup",@"AXFilename":@"test.pdf"}];
  held=NO;recording=i==5;interruption=i==6||i==12;
  if(i==7)app=fakeApp=@{@"AXFocusedWindow":@{@"AXTitle":@"切换对话"}};
  for(int j=0;j<170;j++){clockTime+=.04;tick();}
  // 13/14: attachment present but not uploading -> still sent (same as 1.6)
  if(clicks!=(i==0||i==1||i==8||i==13||i==14||i==16)){NSLog(@"FAIL %@ %d %d %@",k,i,clicks,status);return 1;}
 }
 NSLog(@"PASS %@ 17",k);
 }
}}
